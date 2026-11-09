const PORT = process.env.PORT || 3000;
const BASE_URL = `http://localhost:${PORT}`;

async function runTests() {
  console.log(`=== RUNNING TESTS ON ${BASE_URL} ===`);

  console.log("\n0. Testing POST /api/auth/login (Admin & Lecturer & Student)...");
  // Admin Login
  const adminLoginRes = await fetch(`${BASE_URL}/api/auth/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      email: "admin@adminkampus.com",
      password: "adminkampus123",
      role: "ADMIN",
    }),
  });
  const adminLoginData = await adminLoginRes.json();
  console.log("Admin Login Status:", adminLoginRes.status, "- Token:", adminLoginData.token ? "OK" : "FAILED");
  const adminToken = adminLoginData.token;

  // Student Login
  const studentLoginRes = await fetch(`${BASE_URL}/api/auth/login`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({
      identifier: "10124001",
      password: "10124001",
      role: "STUDENT",
    }),
  });
  const studentLoginData = await studentLoginRes.json();
  console.log("Student Login Status:", studentLoginRes.status, "- Student:", studentLoginData.student?.name);

  console.log("\n1. Testing POST /api/qr/rotate...");
  const rotateRes = await fetch(`${BASE_URL}/api/qr/rotate`, {
    method: "POST",
    headers: { "Content-Type": "application/json" },
    body: JSON.stringify({ sessionId: "55555555-5555-5555-5555-555555555501" }),
  });
  const rotateData = await rotateRes.json();
  console.log("Status:", rotateRes.status);
  console.log("Token Generated:", rotateData.token ? `${rotateData.token.substring(0, 16)}...` : null);
  console.log("Expires At:", rotateData.expiresAt);
  console.log("Validity Seconds:", rotateData.validitySeconds);

  if (rotateData.token) {
    console.log("\n2. Testing POST /api/attendance/scan with fresh 5s token...");
    const scanRes = await fetch(`${BASE_URL}/api/attendance/scan`, {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: JSON.stringify({
        sessionId: "55555555-5555-5555-5555-555555555501",
        token: rotateData.token,
        studentNim: "10124001",
      }),
    });
    const scanData = await scanRes.json();
    console.log("Scan Status:", scanRes.status);
    console.log("Scan Result:", scanData.message || scanData.error);
    if (scanData.data) {
      console.log("Student:", scanData.data.studentName, "(NIM: " + scanData.data.studentNim + ")");
      console.log("Parent WhatsApp Target:", scanData.data.parentPhone);
    }
  }

  const authHeaders = {
    "Content-Type": "application/json",
    ...(adminToken ? { Authorization: `Bearer ${adminToken}` } : {}),
  };

  console.log("\n3. Testing GET /api/admin/schedules (with Admin Token)...");
  const schedRes = await fetch(`${BASE_URL}/api/admin/schedules`, {
    headers: authHeaders,
  });
  const schedData = await schedRes.json();
  console.log("Schedules Count:", Array.isArray(schedData) ? schedData.length : schedData.error);

  console.log("\n4. Testing GET /api/admin/lecturers (with Admin Token)...");
  const lectRes = await fetch(`${BASE_URL}/api/admin/lecturers`, {
    headers: authHeaders,
  });
  const lectData = await lectRes.json();
  console.log("Lecturers Count:", Array.isArray(lectData) ? lectData.length : lectData.error);

  console.log("\n5. Testing GET /api/admin/students (with Admin Token)...");
  const studRes = await fetch(`${BASE_URL}/api/admin/students`, {
    headers: authHeaders,
  });
  const studData = await studRes.json();
  console.log("Students Count:", Array.isArray(studData) ? studData.length : studData.error);
  if (Array.isArray(studData) && studData.length > 0) {
    console.log("Parent Phone format:", studData[0]?.parent_phone);
  }
}

runTests();
