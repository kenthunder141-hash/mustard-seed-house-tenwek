-- Migration 0001: initial Mustard Seed House operational schema
-- Apply with: npx wrangler d1 migrations apply msh-tenwek-db --remote
-- Mustard Seed House Tenwek
-- D1 / SQLite initial schema. Apply only to a newly created project database.
PRAGMA foreign_keys = ON;

CREATE TABLE IF NOT EXISTS staff_profiles (
  id TEXT PRIMARY KEY,
  auth_subject TEXT NOT NULL UNIQUE,
  full_name TEXT NOT NULL,
  email TEXT NOT NULL COLLATE NOCASE UNIQUE,
  phone TEXT,
  role TEXT NOT NULL CHECK (role IN (
    'administrator','reception','gate_officer','bed_allocation',
    'nurse_aid','donations_finance','supervisor'
  )),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

-- A person is recorded once. Their role in a stay (patient, caregiver, visitor)
-- is expressed by the linked operational records, not by duplicating identity.
CREATE TABLE IF NOT EXISTS people (
  id TEXT PRIMARY KEY,
  full_name TEXT NOT NULL,
  age_years INTEGER CHECK (age_years IS NULL OR age_years BETWEEN 0 AND 120),
  gender TEXT CHECK (gender IS NULL OR gender IN ('female','male','other','not_recorded')),
  county_of_residence TEXT,
  phone TEXT,
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  created_by TEXT REFERENCES staff_profiles(id)
);

CREATE TABLE IF NOT EXISTS guest_cases (
  id TEXT PRIMARY KEY,
  caregiver_person_id TEXT NOT NULL REFERENCES people(id),
  patient_person_id TEXT REFERENCES people(id),
  patient_facility TEXT DEFAULT 'Tenwek Hospital',
  patient_location TEXT,
  patient_status TEXT NOT NULL DEFAULT 'admitted'
    CHECK (patient_status IN ('admitted','discharged','referred','unknown','not_applicable')),
  caregiver_relationship TEXT,
  other_family_member TEXT,
  condition_summary TEXT,
  accommodation_reason TEXT,
  status TEXT NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','active','departed','cancelled')),
  arrival_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  expected_departure_at TEXT,
  departed_at TEXT,
  notes TEXT,
  created_by TEXT REFERENCES staff_profiles(id),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  CHECK (patient_person_id IS NULL OR patient_person_id <> caregiver_person_id)
);

CREATE TABLE IF NOT EXISTS gate_movements (
  id TEXT PRIMARY KEY,
  gate_code TEXT NOT NULL CHECK (gate_code IN ('A','B','C')),
  person_id TEXT REFERENCES people(id),
  person_name_snapshot TEXT NOT NULL,
  person_category TEXT NOT NULL
    CHECK (person_category IN ('guest','caregiver','patient','staff','visitor','supplier','other')),
  movement_type TEXT NOT NULL CHECK (movement_type IN ('entry','exit')),
  purpose TEXT,
  related_guest_case_id TEXT REFERENCES guest_cases(id),
  occurred_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  recorded_by TEXT NOT NULL REFERENCES staff_profiles(id),
  notes TEXT
);

CREATE TABLE IF NOT EXISTS rooms (
  id TEXT PRIMARY KEY,
  permanent_code TEXT NOT NULL UNIQUE COLLATE NOCASE,
  display_name TEXT NOT NULL,
  floor_label TEXT,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

CREATE TABLE IF NOT EXISTS beds (
  id TEXT PRIMARY KEY,
  room_id TEXT REFERENCES rooms(id),
  permanent_code TEXT NOT NULL UNIQUE COLLATE NOCASE,
  display_name TEXT NOT NULL,
  bed_type TEXT NOT NULL CHECK (bed_type IN ('single','bunk_upper','bunk_lower','mattress','other')),
  capacity INTEGER NOT NULL DEFAULT 1 CHECK (capacity IN (1,2)),
  operational_status TEXT NOT NULL DEFAULT 'available'
    CHECK (operational_status IN ('available','not_in_use','maintenance')),
  is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  updated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

-- One row per accommodated person. Overflow mattress spaces may have capacity 2.
CREATE TABLE IF NOT EXISTS bed_allocations (
  id TEXT PRIMARY KEY,
  bed_id TEXT NOT NULL REFERENCES beds(id),
  guest_case_id TEXT NOT NULL REFERENCES guest_cases(id),
  person_id TEXT NOT NULL REFERENCES people(id),
  allocated_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  released_at TEXT,
  released_by TEXT REFERENCES staff_profiles(id),
  release_reason TEXT,
  allocated_by TEXT NOT NULL REFERENCES staff_profiles(id),
  notes TEXT,
  CHECK (released_at IS NULL OR released_at >= allocated_at)
);

CREATE UNIQUE INDEX IF NOT EXISTS idx_one_active_allocation_per_person
  ON bed_allocations(person_id) WHERE released_at IS NULL;
CREATE INDEX IF NOT EXISTS idx_allocations_bed_active
  ON bed_allocations(bed_id, released_at);
CREATE INDEX IF NOT EXISTS idx_allocations_case
  ON bed_allocations(guest_case_id, allocated_at);

-- Prevent exceeding each bed's capacity. Enforced in the database, not just the UI.
CREATE TRIGGER IF NOT EXISTS trg_bed_allocation_capacity
BEFORE INSERT ON bed_allocations
WHEN NEW.released_at IS NULL
BEGIN
  SELECT CASE
    WHEN (SELECT operational_status FROM beds WHERE id = NEW.bed_id) <> 'available'
      THEN RAISE(ABORT, 'Bed is not available')
    WHEN (SELECT COUNT(*) FROM bed_allocations
          WHERE bed_id = NEW.bed_id AND released_at IS NULL)
         >= (SELECT capacity FROM beds WHERE id = NEW.bed_id)
      THEN RAISE(ABORT, 'Bed capacity reached')
  END;
END;

CREATE TABLE IF NOT EXISTS welfare_checks (
  id TEXT PRIMARY KEY,
  guest_case_id TEXT NOT NULL REFERENCES guest_cases(id),
  person_id TEXT NOT NULL REFERENCES people(id),
  checked_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  observation TEXT NOT NULL,
  support_provided TEXT,
  referral_required INTEGER NOT NULL DEFAULT 0 CHECK (referral_required IN (0,1)),
  referral_details TEXT,
  follow_up_due_at TEXT,
  recorded_by TEXT NOT NULL REFERENCES staff_profiles(id),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now'))
);

CREATE TABLE IF NOT EXISTS donations (
  id TEXT PRIMARY KEY,
  received_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  donor_name TEXT,
  donation_type TEXT NOT NULL
    CHECK (donation_type IN ('cash','food','clothing','bedding','medical_support','other')),
  description TEXT NOT NULL,
  quantity REAL CHECK (quantity IS NULL OR quantity >= 0),
  unit TEXT,
  amount_kes REAL CHECK (amount_kes IS NULL OR amount_kes >= 0),
  receipt_number TEXT UNIQUE,
  received_at_gate TEXT CHECK (received_at_gate IS NULL OR received_at_gate IN ('A','B','C')),
  related_guest_case_id TEXT REFERENCES guest_cases(id),
  recorded_by TEXT NOT NULL REFERENCES staff_profiles(id),
  handed_over_to TEXT,
  handover_at TEXT,
  notes TEXT
);

CREATE TABLE IF NOT EXISTS departures (
  id TEXT PRIMARY KEY,
  guest_case_id TEXT NOT NULL REFERENCES guest_cases(id),
  person_id TEXT NOT NULL REFERENCES people(id),
  departed_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  destination TEXT,
  handover_notes TEXT,
  bed_release_confirmed INTEGER NOT NULL DEFAULT 0 CHECK (bed_release_confirmed IN (0,1)),
  recorded_by TEXT NOT NULL REFERENCES staff_profiles(id)
);

CREATE TABLE IF NOT EXISTS notifications (
  id TEXT PRIMARY KEY,
  event_type TEXT NOT NULL,
  title TEXT NOT NULL,
  message TEXT NOT NULL,
  related_record_type TEXT,
  related_record_id TEXT,
  target_role TEXT CHECK (target_role IS NULL OR target_role IN (
    'administrator','reception','gate_officer','bed_allocation',
    'nurse_aid','donations_finance','supervisor'
  )),
  created_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  read_at TEXT,
  read_by TEXT REFERENCES staff_profiles(id)
);

-- Append-only activity record at application level; do not expose update/delete routes.
CREATE TABLE IF NOT EXISTS audit_events (
  id TEXT PRIMARY KEY,
  actor_staff_id TEXT REFERENCES staff_profiles(id),
  actor_label TEXT NOT NULL,
  action TEXT NOT NULL,
  record_type TEXT NOT NULL,
  record_id TEXT,
  occurred_at TEXT NOT NULL DEFAULT (strftime('%Y-%m-%dT%H:%M:%fZ','now')),
  ip_fingerprint TEXT,
  details_json TEXT CHECK (details_json IS NULL OR json_valid(details_json))
);

CREATE INDEX IF NOT EXISTS idx_people_name ON people(full_name);
CREATE INDEX IF NOT EXISTS idx_cases_status_arrival ON guest_cases(status, arrival_at);
CREATE INDEX IF NOT EXISTS idx_gate_time ON gate_movements(occurred_at DESC);
CREATE INDEX IF NOT EXISTS idx_welfare_case_time ON welfare_checks(guest_case_id, checked_at DESC);
CREATE INDEX IF NOT EXISTS idx_donations_time ON donations(received_at DESC);
CREATE INDEX IF NOT EXISTS idx_notifications_role_time ON notifications(target_role, created_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_time ON audit_events(occurred_at DESC);
CREATE INDEX IF NOT EXISTS idx_audit_record ON audit_events(record_type, record_id);

-- Permanent room/bed identifiers cannot be renamed while any linked space is occupied.
CREATE TRIGGER IF NOT EXISTS trg_block_occupied_bed_rename
BEFORE UPDATE OF permanent_code, display_name ON beds
WHEN (NEW.permanent_code <> OLD.permanent_code OR NEW.display_name <> OLD.display_name)
 AND EXISTS (SELECT 1 FROM bed_allocations WHERE bed_id = OLD.id AND released_at IS NULL)
BEGIN
  SELECT RAISE(ABORT, 'Cannot rename an occupied bed');
END;

CREATE TRIGGER IF NOT EXISTS trg_block_occupied_room_rename
BEFORE UPDATE OF permanent_code, display_name ON rooms
WHEN (NEW.permanent_code <> OLD.permanent_code OR NEW.display_name <> OLD.display_name)
 AND EXISTS (
   SELECT 1 FROM beds b JOIN bed_allocations a ON a.bed_id = b.id
   WHERE b.room_id = OLD.id AND a.released_at IS NULL
 )
BEGIN
  SELECT RAISE(ABORT, 'Cannot rename a room containing an occupied bed');
END;

-- Keep occupancy status derived from active allocations; operational_status remains
-- the administrator-controlled availability/maintenance switch.
CREATE VIEW IF NOT EXISTS bed_live_status AS
SELECT
  b.id AS bed_id, b.permanent_code, b.display_name, b.bed_type, b.capacity,
  b.operational_status, r.id AS room_id, r.permanent_code AS room_code,
  r.display_name AS room_name, r.floor_label,
  COUNT(a.id) AS occupants,
  CASE
    WHEN b.is_active = 0 THEN 'inactive'
    WHEN b.operational_status <> 'available' THEN b.operational_status
    WHEN COUNT(a.id) >= b.capacity THEN 'occupied'
    WHEN COUNT(a.id) > 0 THEN 'partly_occupied'
    ELSE 'available'
  END AS live_status
FROM beds b
LEFT JOIN rooms r ON r.id = b.room_id
LEFT JOIN bed_allocations a ON a.bed_id = b.id AND a.released_at IS NULL
GROUP BY b.id;
