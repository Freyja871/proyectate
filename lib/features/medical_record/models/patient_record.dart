//Consultas Paciente
class PatientRecord {
  final String? id;
  final String? organizationId;
  final String name;
  final String curp;
  final DateTime? birthDate;
  final String? biologicalSex;
  final String? bloodType;
  final List<String> allergies;
  final String? emergencyContact;
  final VitalSigns? latestVitals;
  final List<VitalSigns> vitalsHistory;
  final List<ConsultationRecord> consultations;

  const PatientRecord({
    this.id,
    this.organizationId,
    required this.name,
    required this.curp,
    this.birthDate,
    this.biologicalSex,
    this.bloodType,
    this.allergies = const [],
    this.emergencyContact,
    this.latestVitals,
    this.vitalsHistory = const [],
    this.consultations = const [],
  });

  int? get age {
    final birth = birthDate;
    if (birth == null) return null;

    final today = DateTime.now();
    var years = today.year - birth.year;
    if (today.month < birth.month ||
        (today.month == birth.month && today.day < birth.day)) {
      years--;
    }
    return years;
  }
}

class VitalSigns {
  final DateTime measuredAt;
  final double? weightKg;
  final double? heightCm;
  final int? systolic;
  final int? diastolic;
  final double? temperatureC;
  final int? oxygenSaturation;
  final String recordedByName;
  final String? consultationId;
  final String? consultationDoctorName;
  final List<String> prescriptionIds;

  const VitalSigns({
    required this.measuredAt,
    this.weightKg,
    this.heightCm,
    this.systolic,
    this.diastolic,
    this.temperatureC,
    this.oxygenSaturation,
    this.recordedByName = 'Personal de salud',
    this.consultationId,
    this.consultationDoctorName,
    this.prescriptionIds = const [],
  });

  String get bloodPressure {
    if (systolic == null || diastolic == null) return 'Sin registro';
    return '$systolic/$diastolic mmHg';
  }
}

class PrescriptionItem {
  final String medication;
  final String? concentration;
  final String? dose;
  final String? route;
  final String? frequency;
  final String? duration;
  final String? instructions;

  const PrescriptionItem({
    required this.medication,
    this.concentration,
    this.dose,
    this.route,
    this.frequency,
    this.duration,
    this.instructions,
  });
}

class ConsultationRecord {
  final String? id;
  final DateTime date;
  final String doctorName;
  final String reason;
  final VitalSigns? vitals;
  final String diagnosis;
  final String treatment;
  final String treatmentPlan;
  // Son notas de la consulta para el paciente no son notas privadas.
  final String consultationNote;
  final List<String> prescriptionIds;
  final List<PrescriptionItem> prescriptionItems;

  const ConsultationRecord({
    this.id,
    required this.date,
    required this.doctorName,
    required this.reason,
    this.vitals,
    required this.diagnosis,
    required this.treatment,
    this.treatmentPlan = '',
    required this.consultationNote,
    this.prescriptionIds = const [],
    this.prescriptionItems = const [],
  });
}
