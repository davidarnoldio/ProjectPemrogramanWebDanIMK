import { NextResponse } from "next/server";
import fs from "fs/promises";
import path from "path";
import crypto from "crypto";
import { supabaseAdmin } from "@/lib/supabase";

const ALLOWED_EXTENSIONS = [".jpg", ".jpeg", ".png", ".webp", ".pdf"];
const MAX_FILE_SIZE_BYTES = 5 * 1024 * 1024; // 5 MB

export async function POST(req: Request) {
  try {
    const contentType = req.headers.get("content-type") || "";
    let fileName = "";
    let fileBuffer: Buffer;
    let mimeType = "image/jpeg";

    if (contentType.includes("multipart/form-data")) {
      const formData = await req.formData();
      const file = formData.get("file") as File | null;

      if (!file) {
        return NextResponse.json(
          { error: "File tidak ditemukan dalam form data." },
          { status: 400 }
        );
      }

      mimeType = file.type || "application/octet-stream";
      const bytes = await file.arrayBuffer();
      fileBuffer = Buffer.from(bytes);

      const rawExt = path.extname(file.name).toLowerCase() || ".jpg";
      if (!ALLOWED_EXTENSIONS.includes(rawExt)) {
        return NextResponse.json(
          { error: "Format berkas tidak diizinkan. Hanya menerima file JPG, PNG, WEBP, atau PDF." },
          { status: 400 }
        );
      }

      const randomId = crypto.randomUUID().slice(0, 8);
      fileName = `surat_${Date.now()}_${randomId}${rawExt}`;
    } else {
      // JSON body with base64
      const body = await req.json();
      const { base64, name } = body;

      if (!base64) {
        return NextResponse.json(
          { error: "Data base64 file wajib disertakan." },
          { status: 400 }
        );
      }

      const rawExt = name ? path.extname(name).toLowerCase() : ".jpg";
      if (!ALLOWED_EXTENSIONS.includes(rawExt)) {
        return NextResponse.json(
          { error: "Format berkas tidak diizinkan. Hanya menerima file JPG, PNG, WEBP, atau PDF." },
          { status: 400 }
        );
      }

      // Detect MIME type if available in data URI
      const mimeMatch = base64.match(/^data:([^;]+);base64,/);
      if (mimeMatch) {
        mimeType = mimeMatch[1];
      }

      const base64Data = base64.replace(/^data:[^;]+;base64,/, "");
      fileBuffer = Buffer.from(base64Data, "base64");

      const randomId = crypto.randomUUID().slice(0, 8);
      fileName = `surat_${Date.now()}_${randomId}${rawExt || ".jpg"}`;
    }

    // 1. File size check (max 5MB)
    if (fileBuffer.length > MAX_FILE_SIZE_BYTES) {
      return NextResponse.json(
        { error: "Ukuran berkas melebihi batas maksimal 5 MB." },
        { status: 400 }
      );
    }

    let publicUrl = "";
    let storageErrorMessage = "";

    // 2. Try Supabase Storage upload (auto-create public "attachments" bucket if missing)
    try {
      let { data: storageData, error: storageError } = await supabaseAdmin.storage
        .from("attachments")
        .upload(fileName, fileBuffer, {
          contentType: mimeType,
          upsert: true,
        });

      if (
        storageError &&
        /not found|bucket/i.test(storageError.message || "")
      ) {
        await supabaseAdmin.storage.createBucket("attachments", {
          public: true,
          fileSizeLimit: MAX_FILE_SIZE_BYTES,
        });

        const retry = await supabaseAdmin.storage
          .from("attachments")
          .upload(fileName, fileBuffer, {
            contentType: mimeType,
            upsert: true,
          });
        storageData = retry.data;
        storageError = retry.error;
      }

      if (!storageError && storageData) {
        const { data: publicUrlData } = supabaseAdmin.storage
          .from("attachments")
          .getPublicUrl(fileName);
        publicUrl = publicUrlData.publicUrl;
      } else if (storageError) {
        storageErrorMessage = storageError.message;
      }
    } catch (sbErr: any) {
      storageErrorMessage = sbErr?.message || "Supabase Storage error";
      console.warn("Supabase Storage fallback:", sbErr);
    }

    // 3. Fallback to local public/uploads directory ONLY in non-serverless environments
    const isServerless = Boolean(
      process.env.VERCEL || process.env.AWS_LAMBDA_FUNCTION_NAME
    );

    if (!publicUrl) {
      if (isServerless) {
        return NextResponse.json(
          {
            error: `Gagal menyimpan lampiran ke Supabase Storage (${
              storageErrorMessage || "pastikan bucket 'attachments' tersedia dan bersifat public"
            }).`,
          },
          { status: 503 }
        );
      }

      const uploadsDir = path.join(process.cwd(), "public", "uploads");
      await fs.mkdir(uploadsDir, { recursive: true });
      const filePath = path.join(uploadsDir, fileName);
      await fs.writeFile(filePath, fileBuffer);
      publicUrl = `/uploads/${fileName}`;
    }

    return NextResponse.json({
      success: true,
      url: publicUrl,
      fileName,
      size: fileBuffer.length,
      mimeType,
      message: "File surat izin berhasil diunggah.",
    });
  } catch (error: any) {
    console.error("Upload error:", error);
    return NextResponse.json(
      { error: error.message || "Gagal mengunggah file." },
      { status: 500 }
    );
  }
}
