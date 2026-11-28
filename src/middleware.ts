import { NextResponse, type NextRequest } from "next/server";
import { verifySessionToken, COOKIE_NAME } from "@/lib/auth";

export async function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl;

  // 1. Extract session token from cookie or Authorization header
  const cookieToken = request.cookies.get(COOKIE_NAME)?.value;
  const authHeader = request.headers.get("authorization") || "";
  const token = cookieToken || (authHeader.startsWith("Bearer ") ? authHeader.substring(7) : null);

  const session = token ? await verifySessionToken(token) : null;

  // 2. Redirect logged-in users away from login pages
  if (pathname === "/admin/login") {
    if (session && session.role === "ADMIN") {
      return NextResponse.redirect(new URL("/admin/dashboard", request.url));
    }
    return NextResponse.next();
  }

  if (pathname === "/lecturer/login") {
    if (session && session.role === "LECTURER") {
      return NextResponse.redirect(new URL("/lecturer/dashboard", request.url));
    }
    return NextResponse.next();
  }

  // 3. Protect Admin Web Pages
  if (pathname.startsWith("/admin")) {
    if (!session || session.role !== "ADMIN") {
      const loginUrl = new URL("/admin/login", request.url);
      loginUrl.searchParams.set("redirect", pathname);
      return NextResponse.redirect(loginUrl);
    }
    return NextResponse.next();
  }

  // 4. Protect Lecturer Web Pages (allow ADMIN to open/monitor /lecturer/sessions/*)
  if (pathname.startsWith("/lecturer")) {
    if (!session || (session.role !== "LECTURER" && session.role !== "ADMIN")) {
      const loginUrl = new URL("/lecturer/login", request.url);
      loginUrl.searchParams.set("redirect", pathname);
      return NextResponse.redirect(loginUrl);
    }
    return NextResponse.next();
  }

  // 5. Protect Admin API Endpoints (allow LECTURER where Lecturer Dashboard legitimately reads/manages schedules)
  if (pathname.startsWith("/api/admin")) {
    const isScheduleEndpoint = pathname.startsWith("/api/admin/schedules");
    const isReadCatalogEndpoint =
      request.method === "GET" &&
      (pathname.startsWith("/api/admin/courses") || pathname.startsWith("/api/admin/lecturers"));

    if (session && session.role === "ADMIN") {
      return NextResponse.next();
    }
    if (session && session.role === "LECTURER" && (isScheduleEndpoint || isReadCatalogEndpoint)) {
      return NextResponse.next();
    }

    if (!session) {
      return NextResponse.json(
        { error: "Akses ditolak: Silakan login terlebih dahulu." },
        { status: 401 }
      );
    }

    return NextResponse.json(
      { error: "Akses ditolak: Diperlukan hak akses Administrator." },
      { status: 403 }
    );
  }

  // 6. Protect Lecturer & QR Rotation APIs
  if (pathname.startsWith("/api/lecturer") || pathname.startsWith("/api/qr/rotate")) {
    if (!session || (session.role !== "LECTURER" && session.role !== "ADMIN")) {
      return NextResponse.json(
        { error: "Akses ditolak: Diperlukan hak akses Dosen atau Administrator." },
        { status: 401 }
      );
    }
    return NextResponse.next();
  }

  // 7. Protect Student, Attendance Scan, and Upload APIs
  if (
    pathname.startsWith("/api/student") ||
    pathname.startsWith("/api/attendance/scan") ||
    pathname.startsWith("/api/upload")
  ) {
    if (!session) {
      return NextResponse.json(
        { error: "Akses ditolak: Silakan login terlebih dahulu." },
        { status: 401 }
      );
    }
    return NextResponse.next();
  }

  return NextResponse.next();
}

export const config = {
  matcher: [
    "/admin/:path*",
    "/lecturer/:path*",
    "/api/admin/:path*",
    "/api/lecturer/:path*",
    "/api/qr/rotate",
    "/api/student/:path*",
    "/api/attendance/scan",
    "/api/upload",
  ],
};

