import 'app_state.dart';
import 'db.dart';

/// Role-based access control. A person can hold several roles; the admin (Super Admin, who created the organisation) holds all of them.
/// The same matrix is enforced by the spreadsheet script (google-apps-script/Code.gs): a device never receives a record its roles
/// and assignments may not read, and the sheet refuses writes the roles may not make. Hiding screens is never the only control.
const roleLabels = <String, String>{
  'org_admin': 'Organisation Admin',
  'head': 'Institute Head',
  'faculty': 'Trainer',
  'counsellor': 'Counsellor',
  'accountant': 'Accounts',
  'student': 'Trainee',
};

const roleHelp = <String, String>{
  'org_admin': 'Everything: courses, batches, trainees, fees, certificates, users and reports.',
  'head': 'All data and approvals (fee waivers, certificates), reports.',
  'faculty': 'Own batches: marks attendance, sets assessments, enters marks, shares material.',
  'counsellor': 'Enquiries, follow-ups and admissions.',
  'accountant': 'Fees: instalments, receipts, dues and reminders.',
  'student': 'Own attendance, results, fees and certificate.',
};

/// Record types. `null` = every approved user.
const _read = <String, Set<String>?>{
  'unit': null,
  'course': null,
  'batch': null,
  'enquiry': {'org_admin', 'head', 'counsellor'},
  'student': {'org_admin', 'head', 'trainer', 'counsellor', 'accountant', 'student'},
  'attendance': {'org_admin', 'head', 'trainer', 'counsellor', 'accountant', 'student'},
  'test': null,
  'result': {'org_admin', 'head', 'trainer', 'counsellor', 'accountant', 'student'},
  'fee': {'org_admin', 'head', 'accountant', 'student'},
  'material': null,
  'certificate': {'org_admin', 'head', 'student'},
  'settings': null, 'audit': null,
};
const _write = <String, Set<String>?>{
  'unit': {'org_admin'},
  'course': {'org_admin', 'head'},
  'batch': {'org_admin', 'head'},
  'enquiry': {'org_admin', 'head', 'counsellor'},
  'student': {'org_admin', 'head', 'counsellor'},
  'attendance': {'org_admin', 'head', 'trainer'},
  'test': {'org_admin', 'head', 'trainer'},
  'result': {'org_admin', 'head', 'trainer'},
  'fee': {'org_admin', 'head', 'accountant'},
  'material': {'org_admin', 'head', 'trainer'},
  'certificate': {'org_admin', 'head', 'counsellor', 'student'},
  'settings': <String>{}, 'audit': null,
};

/// Types whose records belong to one branch / department (`unitId`); a person only sees the units they are assigned to.
const scopedTypes = <String>{'batch', 'enquiry', 'student', 'attendance', 'test', 'result', 'fee', 'certificate'};
/// Types a person may always read when they created the record themselves.
const ownReadTypes = <String>{'student', 'attendance', 'result', 'fee', 'certificate'};
/// For these types only the listed roles see every record; anyone else with access to the type sees only the records they created
/// or that are about them (`mobile` equals their number).
const readAllRoles = <String, Set<String>>{
  'student': {'org_admin', 'head', 'trainer', 'counsellor', 'accountant'},
  'attendance': {'org_admin', 'head', 'trainer', 'counsellor', 'accountant'},
  'result': {'org_admin', 'head', 'trainer', 'counsellor', 'accountant'},
  'fee': {'org_admin', 'head', 'accountant'},
  'certificate': {'org_admin', 'head', 'counsellor'}
};
/// Roles that see every unit's records of a type.
const allUnitsFor = <String, Set<String>>{
  'batch': {'head', 'trainer', 'counsellor', 'accountant'},
  'enquiry': {'head', 'trainer', 'counsellor', 'accountant'},
  'student': {'head', 'trainer', 'counsellor', 'accountant'},
  'attendance': {'head', 'trainer', 'counsellor', 'accountant'},
  'test': {'head', 'trainer', 'counsellor', 'accountant'},
  'result': {'head', 'trainer', 'counsellor', 'accountant'},
  'fee': {'head', 'trainer', 'counsellor', 'accountant'},
  'certificate': {'head', 'trainer', 'counsellor', 'accountant'}
};

class Perms {
  static AppState get _a => AppState.instance;

  static bool _has(Set<String>? allowed) {
    if (_a.isAdmin) return true;
    if (allowed == null) return true;
    return _a.roles.any(allowed.contains);
  }

  static bool hasRole(String r) => _a.isAdmin || _a.roles.contains(r);
  static bool hasAny(Set<String> r) => _a.isAdmin || _a.roles.any(r.contains);
  static bool get seesAllUnits => _a.isAdmin || _a.roles.contains('org_admin') || _a.roles.contains('auditor');

  static bool canRead(String type) => _has(_read[type]) || ownReadTypes.contains(type);
  static bool canWrite(String type) => _has(_write[type]);

  /// Record-level rule (mirror of visible_() in Code.gs).
  static bool canSee(Rec r) {
    final t = r.type;
    if (_a.isAdmin) return true;
    if (ownReadTypes.contains(t) && r.by == _a.mobile) return true;
    if (!_has(_read[t])) return false;
    final all = readAllRoles[t];
    if (all != null && !_a.roles.any(all.contains)) {
      if (r.by != _a.mobile && r.s('mobile') != _a.mobile) return false;
    }
    if (scopedTypes.contains(t)) return _inScope(r);
    return true;
  }

  static bool _inScope(Rec r) {
    final m = r.s('unitId');
    if (m.isEmpty || seesAllUnits) return true;
    final all = allUnitsFor[r.type];
    if (all != null && _a.roles.any(all.contains)) return true;
    return _a.scope.contains(m);
  }

  static bool get manageUsers => _a.isAdmin;
  static bool get reports => _a.isAdmin || _a.roles.any(const {'org_admin', 'head', 'trainer', 'accountant', 'counsellor'}.contains);

  static String rolesText(List<String> r) => r.isEmpty ? roleLabels['student'] ?? '' : r.map((x) => roleLabels[x] ?? x).join(', ');
}
