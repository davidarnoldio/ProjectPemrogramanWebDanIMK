import fs from "fs";
import path from "path";
import {
  Lecturer,
  Course,
  ClassSchedule,
  Student,
  ClassSession,
  Attendance,
  Permission,
} from "./supabase";

const LOCAL_DB_PATH = path.join(process.cwd(), ".ug-local-db.json");
const IS_SERVERLESS = Boolean(
  process.env.VERCEL || process.env.AWS_LAMBDA_FUNCTION_NAME
);

// In-Memory Seed Store matching supabase/schema_and_seed.sql
export const initialLecturers: Lecturer[] = [];

export const initialCourses: Course[] = [
  {
    id: "22222222-2222-2222-2222-222222222201",
    code: "AK045201",
    name: "Analisis & Perancangan Sistem Informasi",
    sks: 3,
    department: "Sistem Informasi",
  },
  {
    id: "22222222-2222-2222-2222-222222222202",
    code: "AK045202",
    name: "Pemrograman Web Berbasis Framework",
    sks: 3,
    department: "Sistem Informasi",
  },
  {
    id: "22222222-2222-2222-2222-222222222203",
    code: "AK045203",
    name: "Sistem Basis Data Lanjut",
    sks: 3,
    department: "Sistem Informasi",
  },
  {
    id: "22222222-2222-2222-2222-222222222204",
    code: "IT045301",
    name: "Pemrograman Perangkat Bergerak (Mobile)",
    sks: 3,
    department: "Teknik Informatika",
  },
  {
    id: "22222222-2222-2222-2222-222222222205",
    code: "AK045204",
    name: "Manajemen Proyek Sistem Informasi",
    sks: 2,
    department: "Sistem Informasi",
  },
];

// In-Memory Teaching Schedules Store (Kosong agar diinput/diunggah melalui Portal Admin/Dosen)
export const initialClasses: ClassSchedule[] = [];

export const initialStudents: Student[] = [];

export interface Enrollment {
  id: string;
  class_id: string;
  student_id: string;
}

export const initialEnrollments: Enrollment[] = [];

export const initialSessions: ClassSession[] = [];

export const initialAttendances: Attendance[] = [];

export const initialPermissions: Permission[] = [];

// Global In-Memory Singleton Store
class DatabaseStore {
  lecturers = [...initialLecturers];
  courses = [...initialCourses];
  classes = [...initialClasses];
  students = [...initialStudents];
  enrollments = [...initialEnrollments];
  sessions = [...initialSessions];
  attendances = [...initialAttendances];
  permissions = [...initialPermissions];

  // Helper to populate relations
  getEnrichedClasses(): ClassSchedule[] {
    return this.classes.map((cls) => {
      const course = this.courses.find((c) => c.id === cls.course_id);
      const lecturer = this.lecturers.find((l) => l.id === cls.lecturer_id);
      return {
        ...cls,
        courses: course,
        lecturers: lecturer,
      };
    });
  }

  getEnrichedClass(id: string): ClassSchedule | undefined {
    const cls = this.classes.find((c) => c.id === id);
    if (!cls) return undefined;
    const course = this.courses.find((c) => c.id === cls.course_id);
    const lecturer = this.lecturers.find((l) => l.id === cls.lecturer_id);
    return {
      ...cls,
      courses: course,
      lecturers: lecturer,
    };
  }

  getEnrichedSession(sessionId: string): ClassSession | undefined {
    const session = this.sessions.find((s) => s.id === sessionId);
    if (!session) return undefined;
    const cls = this.getEnrichedClass(session.class_id);
    return {
      ...session,
      classes: cls,
    };
  }

  getAttendancesForSession(sessionId: string): Attendance[] {
    return this.attendances
      .filter((a) => a.session_id === sessionId)
      .map((a) => {
        const student = this.students.find((s) => s.id === a.student_id);
        return {
          ...a,
          students: student,
        };
      });
  }

  getEnrolledStudents(classId: string): Student[] {
    const studentIds = this.enrollments
      .filter((e) => e.class_id === classId)
      .map((e) => e.student_id);
    return this.students.filter((s) => studentIds.includes(s.id));
  }

  addClassSchedule(cls: ClassSchedule) {
    this.classes.unshift(cls);
    // Auto-enroll matching students
    const matchingStudents = this.students.filter(
      (s) => s.class_group.toLowerCase() === cls.class_name.toLowerCase()
    );
    for (const student of matchingStudents) {
      const already = this.enrollments.some(
        (e) => e.class_id === cls.id && e.student_id === student.id
      );
      if (!already) {
        this.enrollments.push({
          id: `e-${Date.now()}-${Math.random().toString(36).substring(2, 6)}`,
          class_id: cls.id,
          student_id: student.id,
        });
      }
    }
  }

  // Rolling valid tokens cache: sessionId -> Map<token, expiresAtTimestamp>
  validTokens: Map<string, Map<string, number>> = new Map();

  addValidToken(sessionId: string, token: string, expiresAtMs: number) {
    if (!this.validTokens.has(sessionId)) {
      this.validTokens.set(sessionId, new Map());
    }
    const sessionMap = this.validTokens.get(sessionId)!;
    sessionMap.set(token, expiresAtMs);

    // Clean up tokens older than 30 seconds
    const now = Date.now();
    sessionMap.forEach((exp, t) => {
      if (now > exp + 30000) {
        sessionMap.delete(t);
      }
    });
  }

  isValidToken(sessionId: string, token: string, activeToken?: string | null): boolean {
    if (activeToken && token === activeToken) return true;

    const sessionMap = this.validTokens.get(sessionId);
    if (!sessionMap) return false;

    const expiresAt = sessionMap.get(token);
    if (!expiresAt) return false;

    // Generous buffer: allow up to 4 seconds of network/clock drift tolerance
    return Date.now() <= expiresAt + 4000;
  }

  // Per-account password store for local/in-memory authentication
  studentPasswords: Map<string, string> = new Map();
  lecturerPasswords: Map<string, string> = new Map();

  constructor() {
    this.syncFromDisk();
  }

  syncFromDisk(): void {
    if (IS_SERVERLESS) return;
    try {
      if (!fs.existsSync(LOCAL_DB_PATH)) return;
      const raw = fs.readFileSync(LOCAL_DB_PATH, "utf8");
      if (!raw.trim()) return;
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed.lecturers)) this.lecturers = parsed.lecturers;
      if (Array.isArray(parsed.courses) && parsed.courses.length > 0) this.courses = parsed.courses;
      if (Array.isArray(parsed.classes)) this.classes = parsed.classes;
      if (Array.isArray(parsed.students)) this.students = parsed.students;
      if (Array.isArray(parsed.enrollments)) this.enrollments = parsed.enrollments;
      if (Array.isArray(parsed.sessions)) this.sessions = parsed.sessions;
      if (Array.isArray(parsed.attendances)) this.attendances = parsed.attendances;
      if (Array.isArray(parsed.permissions)) this.permissions = parsed.permissions;
      if (parsed.studentPasswords && typeof parsed.studentPasswords === "object") {
        this.studentPasswords = new Map(Object.entries(parsed.studentPasswords));
      }
      if (parsed.lecturerPasswords && typeof parsed.lecturerPasswords === "object") {
        this.lecturerPasswords = new Map(Object.entries(parsed.lecturerPasswords));
      }
    } catch (e) {
      console.warn("Local DB read warning:", e);
    }
  }

  persist(): void {
    if (IS_SERVERLESS) return;
    try {
      const payload = {
        lecturers: this.lecturers,
        courses: this.courses,
        classes: this.classes,
        students: this.students,
        enrollments: this.enrollments,
        sessions: this.sessions,
        attendances: this.attendances,
        permissions: this.permissions,
        studentPasswords: Object.fromEntries(this.studentPasswords),
        lecturerPasswords: Object.fromEntries(this.lecturerPasswords),
      };
      fs.writeFileSync(LOCAL_DB_PATH, JSON.stringify(payload, null, 2), "utf8");
    } catch (e) {
      console.warn("Local DB write warning:", e);
    }
  }

  getStudentPassword(nim: string): string {
    return this.studentPasswords.get(nim.toLowerCase()) || nim;
  }

  setStudentPassword(nim: string, newPassword: string): void {
    this.studentPasswords.set(nim.toLowerCase(), newPassword);
  }

  hasChangedStudentPassword(nim: string): boolean {
    return this.studentPasswords.has(nim.toLowerCase());
  }

  getLecturerPassword(nidn: string): string {
    return this.lecturerPasswords.get(nidn.toLowerCase()) || nidn;
  }

  setLecturerPassword(nidn: string, newPassword: string): void {
    this.lecturerPasswords.set(nidn.toLowerCase(), newPassword);
  }
}

// Ensure singleton across Next.js dev reloads
declare global {
  // eslint-disable-next-line no-var
  var __ug_db_store: DatabaseStore | undefined;
}

if (
  !global.__ug_db_store ||
  typeof (global.__ug_db_store as any).isValidToken !== "function" ||
  typeof (global.__ug_db_store as any).getStudentPassword !== "function" ||
  typeof (global.__ug_db_store as any).persist !== "function"
) {
  global.__ug_db_store = new DatabaseStore();
}

export const dbStore = global.__ug_db_store;
