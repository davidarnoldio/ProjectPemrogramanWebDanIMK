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
    const {
      course_id,
      lecturer_id,
      class_name,
      room,
      schedule_day,
      start_time,
      end_time,
      academic_year,
    } = body;

    let existingSchedule: any = null;
    try {
      const { data } = await supabaseAdmin
        .from("classes")
        .select("*, courses(*), lecturers(*)")
        .eq("id", id)
        .maybeSingle();
      if (data) existingSchedule = data;
    } catch (_) {}

    const index = dbStore.classes.findIndex((c) => c.id === id);
    if (!existingSchedule && index !== -1) {
      existingSchedule = dbStore.classes[index];
    }

    if (!existingSchedule) {
      return NextResponse.json(
        { error: "Jadwal perkuliahan tidak ditemukan" },
        { status: 404 }
      );
    }

    const updatePayload: Record<string, any> = {
      ...(course_id && { course_id }),
      ...(lecturer_id && { lecturer_id }),
      ...(class_name && { class_name }),
      ...(room && { room }),
      ...(schedule_day && { schedule_day }),
      ...(start_time && { start_time }),
      ...(end_time && { end_time }),
      ...(academic_year && { academic_year }),
    };

    let updatedRecord: any = null;

    // Supabase update
    try {
      const { data: sbUpdated } = await supabaseAdmin
        .from("classes")
        .update(updatePayload)
        .eq("id", id)
        .select("*, courses(*), lecturers(*)")
        .maybeSingle();
      if (sbUpdated) updatedRecord = sbUpdated;
    } catch (e) {
      console.warn("Supabase update fallback:", e);
    }

    // In-memory update if present
    if (index !== -1) {
      dbStore.classes[index] = {
        ...dbStore.classes[index],
        ...updatePayload,
      };
      dbStore.persist();
      if (!updatedRecord) {
        updatedRecord = dbStore.getEnrichedClass(id);
      }
    }

    return NextResponse.json({
      message: "Jadwal perkuliahan berhasil diperbarui",
      data: updatedRecord || { ...existingSchedule, ...updatePayload },
    });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal mengupdate jadwal" },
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
        .from("classes")
        .select("id")
        .eq("id", id)
        .maybeSingle();
      if (data) target = data;
    } catch (_) {}

    if (!target) {
      target = dbStore.classes.find((c) => c.id === id);
    }

    if (!target) {
      return NextResponse.json(
        { error: "Jadwal perkuliahan tidak ditemukan" },
        { status: 404 }
      );
    }

    // Supabase delete
    try {
      await supabaseAdmin.from("course_enrollments").delete().eq("class_id", id);
      await supabaseAdmin.from("classes").delete().eq("id", id);
    } catch (e) {
      console.warn("Supabase delete fallback:", e);
    }

    // In-memory delete
    dbStore.classes = dbStore.classes.filter((c) => c.id !== id);
    dbStore.enrollments = dbStore.enrollments.filter((e) => e.class_id !== id);
    dbStore.persist();

    return NextResponse.json({ message: "Jadwal perkuliahan berhasil dihapus" });
  } catch (error: any) {
    return NextResponse.json(
      { error: error.message || "Gagal menghapus jadwal" },
      { status: 500 }
    );
  }
}
