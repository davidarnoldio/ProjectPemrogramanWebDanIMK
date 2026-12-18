import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";

export async function PUT(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    dbStore.syncFromDisk();
    const { id } = await params;
    const body = await req.json();
    const { nidn, name, department, email, phone } = body;

    let existingLecturer: any = null;
    try {
      const { data } = await supabaseAdmin
        .from("lecturers")
        .select("*")
        .eq("id", id)
        .maybeSingle();
      if (data) existingLecturer = data;
    } catch (_) {}

    const idx = dbStore.lecturers.findIndex((l) => l.id === id);
    if (!existingLecturer && idx !== -1) {
      existingLecturer = dbStore.lecturers[idx];
    }

    if (!existingLecturer) {
      return NextResponse.json(
        { error: "Dosen tidak ditemukan" },
        { status: 404 }
      );
    }

    const updatePayload: Record<string, any> = {
      ...(nidn && { nidn }),
      ...(name && { name }),
      ...(department && { department }),
      ...(email && { email }),
      ...(phone !== undefined && { phone }),
    };

    let updatedLecturer: any = {
      ...existingLecturer,
      ...updatePayload,
    };

    // Supabase update
    try {
      const { data: sbUpdated } = await supabaseAdmin
        .from("lecturers")
        .update(updatePayload)
        .eq("id", id)
        .select("*")
        .maybeSingle();
      if (sbUpdated) updatedLecturer = sbUpdated;

      if (email && existingLecturer.profile_id && email !== existingLecturer.email) {
        await supabaseAdmin.auth.admin.updateUserById(existingLecturer.profile_id, {
          email,
        });
      }
    } catch (e) {
      console.warn("Supabase update fallback:", e);
    }

    // In-memory update if present
    if (idx !== -1) {
      dbStore.lecturers[idx] = {
        ...dbStore.lecturers[idx],
        ...updatePayload,
      };
    }

    dbStore.persist();

    return NextResponse.json({
      message: "Data dosen berhasil diperbarui",
      data: updatedLecturer,
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengupdate dosen" },
      { status: 500 }
    );
  }
}

export async function DELETE(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    dbStore.syncFromDisk();
    const { id } = await params;

    let target: any = null;
    try {
      const { data } = await supabaseAdmin
        .from("lecturers")
        .select("*")
        .eq("id", id)
        .maybeSingle();
      if (data) target = data;
    } catch (_) {}

    if (!target) {
      target = dbStore.lecturers.find((l) => l.id === id);
    }

    if (!target) {
      return NextResponse.json(
        { error: "Dosen tidak ditemukan" },
        { status: 404 }
      );
    }

    // Supabase delete
    try {
      await supabaseAdmin.from("lecturers").delete().eq("id", id);
      if (target.profile_id) {
        await supabaseAdmin.from("profiles").delete().eq("id", target.profile_id);
        await supabaseAdmin.auth.admin.deleteUser(target.profile_id);
      }
    } catch (e) {
      console.warn("Supabase delete fallback:", e);
    }

    // In-memory delete
    dbStore.lecturers = dbStore.lecturers.filter((l) => l.id !== id);
    if (target.nidn) {
      dbStore.lecturerPasswords.delete(String(target.nidn).toLowerCase());
    }
    dbStore.persist();

    return NextResponse.json({ message: "Data dosen berhasil dihapus" });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal menghapus dosen" },
      { status: 500 }
    );
  }
}
