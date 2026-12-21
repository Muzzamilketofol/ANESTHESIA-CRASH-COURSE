import 'package:flutter/material.dart';
import 'quiz_screen.dart';
import 'study_store.dart';
import 'cache_service.dart';

class MustDoTopicsScreen extends StatelessWidget {
  const MustDoTopicsScreen({super.key, required this.store});
  final StudyStore store;

  static const List<Map<String, dynamic>> topics = [
    {
      'title': 'Malignant Hyperthermia',
      'icon': Icons.whatshot_rounded,
      'color': Colors.redAccent,
      'keywords': ['malignant hyperthermia', 'dantrolene', 'ryanodine'],
    },
    {
      'title': 'Difficult Airway',
      'icon': Icons.air_rounded,
      'color': Colors.orangeAccent,
      'keywords': [
        'difficult airway',
        'cannot intubate',
        'cormack',
        'mallampati',
      ],
    },
    {
      'title': 'Obstetric Emergencies',
      'icon': Icons.pregnant_woman_rounded,
      'color': Colors.pinkAccent,
      'keywords': [
        'preeclampsia',
        'eclampsia',
        'hellp',
        'postpartum hemorrhage',
        'placenta previa',
      ],
    },
    {
      'title': 'Regional Complications',
      'icon': Icons.healing_rounded,
      'color': Colors.purpleAccent,
      'keywords': [
        'epidural hematoma',
        'post dural puncture',
        'pdph',
        'high spinal',
        'total spinal',
      ],
    },
    {
      'title': 'Neuroanesthesia & ICP',
      'icon': Icons.psychology_rounded,
      'color': Colors.blueAccent,
      'keywords': ['icp', 'intracranial pressure', 'mannitol', 'cushing'],
    },
    {
      'title': 'Factor VIII Deficiency',
      'icon': Icons.water_drop_rounded,
      'color': Colors.red,
      'keywords': ['factor viii', 'factor 8', 'hemophilia a', 'von willebrand'],
    },
    {
      'title': 'One Lung Ventilation',
      'icon': Icons.favorite_rounded,
      'color': Colors.teal,
      'keywords': [
        'one lung ventilation',
        'olv',
        'hypoxic pulmonary vasoconstriction',
        'hpv',
      ],
    },
    {
      'title': "King's College Criteria",
      'icon': Icons.medical_services_rounded,
      'color': Colors.amber,
      'keywords': [
        'king',
        'kings',
        'acute liver failure',
        'paracetamol toxicity',
      ],
    },
    {
      'title': 'Lung Resection',
      'icon': Icons.cut_rounded,
      'color': Colors.cyan,
      'keywords': ['lobectomy', 'pneumonectomy', 'dlco', 'ppo-fev1'],
    },
    {
      'title': 'Cardiac Risk (RCRI)',
      'icon': Icons.monitor_heart_rounded,
      'color': Colors.indigoAccent,
      'keywords': [
        'rcri',
        'revised cardiac risk index',
        'mets',
        'cardiac risk',
        'ischemic heart disease',
      ],
    },
    {
      'title': 'Blood Transfusion & Coag',
      'icon': Icons.bloodtype_rounded,
      'color': Colors.red,
      'keywords': [
        'transfusion',
        'massive transfusion',
        'trali',
        'taco',
        'ffp',
        'cryoprecipitate',
        'teg',
        'rotem',
      ],
    },
    {
      'title': 'Pulmonary Function Tests',
      'icon': Icons.air_rounded,
      'color': Colors.lightBlueAccent,
      'keywords': [
        'pft',
        'spirometry',
        'flow volume loop',
        'obstructive',
        'restrictive',
        'fev1',
      ],
    },
    {
      'title': 'Acid-Base & ABG',
      'icon': Icons.science_rounded,
      'color': Colors.greenAccent,
      'keywords': [
        'abg',
        'arterial blood gas',
        'metabolic acidosis',
        'respiratory alkalosis',
        'anion gap',
        'base excess',
      ],
    },
    {
      'title': 'Airway Fire',
      'icon': Icons.local_fire_department_rounded,
      'color': Colors.deepOrangeAccent,
      'keywords': [
        'airway fire',
        'laser surgery',
        'ignition source',
        'oxidizer',
        'endotracheal tube fire',
        'extinguish fire',
        'saline',
        'cautery',
      ],
    },
    {
      'title': 'Neonatal Resuscitation',
      'icon': Icons.child_care_rounded,
      'color': Colors.pinkAccent,
      'keywords': [
        'neonatal resuscitation',
        'nrp',
        'apgar',
        'newborn chest compressions',
        'meconium aspiration',
        'umbilical vein',
        'newborn ventilation',
        'fetal distress',
      ],
    },
    {
      'title': 'Pain Management',
      'icon': Icons.healing_rounded,
      'color': Colors.purpleAccent,
      'keywords': [
        'pain management',
        'pca',
        'patient controlled analgesia',
        'chronic pain',
        'neuropathic pain',
        'opioid tolerance',
        'crps',
        'complex regional pain syndrome',
        'gabapentin',
      ],
    },
    {
      'title': 'Regional Blocks',
      'icon': Icons.accessibility_new_rounded,
      'color': Colors.tealAccent,
      'keywords': [
        'regional block',
        'brachial plexus',
        'spinal anesthesia',
        'epidural',
        'bupivacaine',
        'ropivacaine',
        'local anesthetic toxicity',
        'last',
        'intralipid',
        'nerve block',
        'ultrasound guided',
      ],
    },
    {
      'title': 'TURP Syndrome',
      'icon': Icons.water_drop_rounded,
      'color': Colors.blueGrey,
      'keywords': [
        'turp syndrome',
        'transurethral resection',
        'hyponatremia',
        'glycine toxicity',
        'fluid overload',
        'visual disturbance',
        'ammonia toxicity',
        'irrigation fluid',
      ],
    },
  ];

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('High-yield topics')),
    body: SafeArea(
      child: ListView(
        children: [
          for (final t in topics)
            ListTile(
              title: Text(t['title']),
              leading: Icon(t['icon']),
              trailing: const Icon(Icons.chevron_right),
              onTap: () {
                final words = List<String>.from(t['keywords']);
                final ids =
                    CacheService.bank.search.entries
                        .where((e) => words.any(e.value.contains))
                        .map((e) => e.key)
                        .toList()
                      ..shuffle();
                startSession(context, store, t['title'], ids.take(15));
              },
            ),
        ],
      ),
    ),
  );
}
