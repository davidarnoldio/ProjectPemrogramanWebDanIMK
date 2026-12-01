import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import crypto from "crypto";

export async function GET() {
  try {
    const { data, error } = await supabaseAdmin
      .from("courses")
      .select("*")
      .order("name", { ascending: true });

    if (!error && data && data.length > 0) {
      return NextResponse.json(data);
    }
  } catch (e) {
    console.warn("Supabase query fallback:", e);
  }

  return NextResponse.json(dbStore.courses);
}

export async function POST(req: Request) {
  try {
    const body = await req.json();
    const { code, name, sks = 3, department = "Sistem Informasi" } = body;

    if (!code || !name) {
      return NextResponse.json(
        { error: "Kode dan Nama Mata Kuliah wajib diisi." },
        { status: 400 }
      );
    }

    const existing = dbStore.courses.find(
      (c) => c.code.toLowerCase() === String(code).trim().toLowerCase()
    );
    if (existing) {
      return NextResponse.json(
        { error: `Mata kuliah dengan kode ${code} sudah terdaftar.` },
        { status: 400 }
      );
    }

    const newCourse = {
      id: crypto.randomUUID(),
      code: String(code).trim().toUpperCase(),
      name: String(name).trim(),
      sks: Number(sks) || 3,
      department: String(department).trim(),
    };

    try {
      await supabaseAdmin.from("courses").insert(newCourse);
    } catch (e) {
      console.warn("Supabase course insert fallback:", e);
    }

    dbStore.courses.push(newCourse);
    dbStore.persist();

    return NextResponse.json(
      { message: "Mata kuliah berhasil ditambahkan", data: newCourse },
      { status: 201 }
    );
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal menambahkan mata kuliah" },
      { status: 500 }
    );
  }
}
