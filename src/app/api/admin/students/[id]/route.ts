import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import { normalizeWhatsAppNumber } from "@/lib/utils";

export async function PUT(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;
    const body = await req.json();
    const { name, department, class_group, semester, parent_phone } = body;

    const normalizedParentPhone = parent_phone
      ? normalizeWhatsAppNumber(parent_phone)
      : undefined;

    // Supabase update
    try {
      await supabaseAdmin
        .from("students")
        .update({
          ...(name && { name }),
          ...(department && { department }),
          ...(class_group && { class_group }),
          ...(semester && { semester: Number(semester) }),
          ...(normalizedParentPhone && { parent_phone: normalizedParentPhone }),
        })
        .eq("id", id);
    } catch (e) {
      console.warn("Supabase update fallback:", e);
    }

    // In-memory update
    const idx = dbStore.students.findIndex((s) => s.id === id);
    if (idx === -1) {
      return NextResponse.json(
        { error: "Mahasiswa tidak ditemukan" },
        { status: 404 }
      );
    }

    const prevClassGroup = dbStore.students[idx].class_group;
    dbStore.students[idx] = {
      ...dbStore.students[idx],
      ...(name && { name }),
      ...(department && { department }),
      ...(class_group && { class_group }),
      ...(semester !== undefined && { semester: Number(semester) }),
      ...(normalizedParentPhone && { parent_phone: normalizedParentPhone }),
    };

    // Sync course_enrollments if class_group changed
    if (class_group && class_group.toLowerCase() !== prevClassGroup.toLowerCase()) {
      dbStore.enrollments = dbStore.enrollments.filter((e) => e.student_id !== id);
      const matchingClasses = dbStore.classes.filter(
        (c) => c.class_name.toLowerCase() === String(class_group).toLowerCase()
      );
      for (const cls of matchingClasses) {
        dbStore.enrollments.push({
          id: `e-${Date.now()}-${Math.random().toString(36).substring(2, 6)}`,
          class_id: cls.id,
          student_id: id,
        });
      }
    }

    dbStore.persist();

    return NextResponse.json({
      message: "Data mahasiswa berhasil diperbarui",
      data: dbStore.students[idx],
    });
  } catch (error: any) {
    return NextResponse.json({ error: error.message || "Gagal mengupdate mahasiswa" }, { status: 500 });
  }
}

export async function DELETE(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const { id } = await params;

    const target = dbStore.students.find((s) => s.id === id);
    if (!target) {
      return NextResponse.json(
        { error: "Mahasiswa tidak ditemukan" },
        { status: 404 }
      );
    }

    // Supabase delete
    try {
      await supabaseAdmin.from("students").delete().eq("id", id);
    } catch (e) {
      console.warn("Supabase delete fallback:", e);
    }

    // In-memory delete + cleanup related records & credentials
    dbStore.students = dbStore.students.filter((s) => s.id !== id);
    dbStore.enrollments = dbStore.enrollments.filter((e) => e.student_id !== id);
    dbStore.attendances = dbStore.attendances.filter((a) => a.student_id !== id);
    dbStore.permissions = dbStore.permissions.filter((p) => p.student_id !== id);
    dbStore.studentPasswords.delete(target.nim.toLowerCase());
    dbStore.persist();

    return NextResponse.json({ message: "Data mahasiswa berhasil dihapus" });
  } catch (error: any) {
    return NextResponse.json({ error: error.message || "Gagal menghapus mahasiswa" }, { status: 500 });
  }
}
