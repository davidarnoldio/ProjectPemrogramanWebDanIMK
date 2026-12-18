import { NextResponse } from "next/server";
import { supabaseAdmin } from "@/lib/supabase";
import { dbStore } from "@/lib/store";
import { normalizeWhatsAppNumber } from "@/lib/utils";
import crypto from "crypto";

export async function PUT(
  req: Request,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    dbStore.syncFromDisk();
    const { id } = await params;
    const body = await req.json();
    const { name, department, class_group, semester, parent_phone, reset_device_id, device_id } = body;

    // 1. Lookup existing student (Supabase-first, fallback dbStore)
    let existingStudent: any = null;
    try {
      const { data } = await supabaseAdmin
        .from("students")
        .select("*")
        .eq("id", id)
        .maybeSingle();
      if (data) existingStudent = data;
    } catch (_) {}

    const idx = dbStore.students.findIndex((s) => s.id === id);
    if (!existingStudent && idx !== -1) {
      existingStudent = dbStore.students[idx];
    }

    if (!existingStudent) {
      return NextResponse.json(
        { error: "Mahasiswa tidak ditemukan" },
        { status: 404 }
      );
    }

    const normalizedParentPhone = parent_phone
      ? normalizeWhatsAppNumber(parent_phone)
      : undefined;

    const shouldResetDevice = reset_device_id === true || device_id === null;

    const updatePayload: Record<string, any> = {
      ...(name && { name }),
      ...(department && { department }),
      ...(class_group && { class_group }),
      ...(semester !== undefined && semester !== "" && { semester: Number(semester) }),
      ...(normalizedParentPhone && { parent_phone: normalizedParentPhone }),
      ...(shouldResetDevice && { device_id: null }),
    };

    let updatedStudent: any = {
      ...existingStudent,
      ...updatePayload,
    };

    // 2. Supabase update
    try {
      const { data: sbUpdated } = await supabaseAdmin
        .from("students")
        .update(updatePayload)
        .eq("id", id)
        .select("*")
        .maybeSingle();
      if (sbUpdated) updatedStudent = sbUpdated;
    } catch (e) {
      console.warn("Supabase update fallback:", e);
    }

    const prevClassGroup = existingStudent.class_group || "";
    const classGroupChanged =
      Boolean(class_group) &&
      String(class_group).toLowerCase() !== String(prevClassGroup).toLowerCase();

    // 3. Sync course_enrollments in Supabase if class_group changed
    if (classGroupChanged) {
      try {
        await supabaseAdmin
          .from("course_enrollments")
          .delete()
          .eq("student_id", id);

        const { data: sbClasses } = await supabaseAdmin
          .from("classes")
          .select("id, class_name")
          .ilike("class_name", String(class_group));

        if (sbClasses && sbClasses.length > 0) {
          const rows = sbClasses.map((cls) => ({
            class_id: cls.id,
            student_id: id,
          }));
          await supabaseAdmin.from("course_enrollments").insert(rows);
        }
      } catch (enrollErr) {
        console.warn("Supabase enrollment sync warning:", enrollErr);
      }
    }

    // 4. In-memory update if present
    if (idx !== -1) {
      dbStore.students[idx] = {
        ...dbStore.students[idx],
        ...updatePayload,
      };
    }

    if (classGroupChanged) {
      dbStore.enrollments = dbStore.enrollments.filter((e) => e.student_id !== id);
      const matchingClasses = dbStore.classes.filter(
        (c) => c.class_name.toLowerCase() === String(class_group).toLowerCase()
      );
      for (const cls of matchingClasses) {
        dbStore.enrollments.push({
          id: crypto.randomUUID(),
          class_id: cls.id,
          student_id: id,
        });
      }
    }

    dbStore.persist();

    return NextResponse.json({
      message: shouldResetDevice
        ? "Perangkat mahasiswa berhasil di-reset dan data diperbarui"
        : "Data mahasiswa berhasil diperbarui",
      data: updatedStudent,
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengupdate mahasiswa" },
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
        .from("students")
        .select("*")
        .eq("id", id)
        .maybeSingle();
      if (data) target = data;
    } catch (_) {}

    if (!target) {
      target = dbStore.students.find((s) => s.id === id);
    }

    if (!target) {
      return NextResponse.json(
        { error: "Mahasiswa tidak ditemukan" },
        { status: 404 }
      );
    }

    // 1. Supabase delete (dependent records + student + Auth user)
    try {
      await supabaseAdmin.from("course_enrollments").delete().eq("student_id", id);
      await supabaseAdmin.from("attendances").delete().eq("student_id", id);
      await supabaseAdmin.from("permissions").delete().eq("student_id", id);
      await supabaseAdmin.from("students").delete().eq("id", id);

      if (target.profile_id) {
        await supabaseAdmin.from("profiles").delete().eq("id", target.profile_id);
        await supabaseAdmin.auth.admin.deleteUser(target.profile_id);
      }
    } catch (e) {
      console.warn("Supabase delete fallback:", e);
    }

    // 2. In-memory delete + cleanup related records & credentials
    dbStore.students = dbStore.students.filter((s) => s.id !== id);
    dbStore.enrollments = dbStore.enrollments.filter((e) => e.student_id !== id);
    dbStore.attendances = dbStore.attendances.filter((a) => a.student_id !== id);
    dbStore.permissions = dbStore.permissions.filter((p) => p.student_id !== id);
    if (target.nim) {
      dbStore.studentPasswords.delete(String(target.nim).toLowerCase());
    }
    dbStore.persist();

    return NextResponse.json({ message: "Data mahasiswa berhasil dihapus" });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal menghapus mahasiswa" },
      { status: 500 }
    );
  }
}
