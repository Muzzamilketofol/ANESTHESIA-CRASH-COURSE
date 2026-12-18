import 'package:flutter/material.dart';
import 'quiz_screen.dart';

class MustDoTopicsScreen extends StatelessWidget {
  const MustDoTopicsScreen({super.key});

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
      'keywords': ['difficult airway', 'cannot intubate', 'cormack', 'mallampati'],
    },
    {
      'title': 'Obstetric Emergencies',
      'icon': Icons.pregnant_woman_rounded,
      'color': Colors.pinkAccent,
      'keywords': ['preeclampsia', 'eclampsia', 'hellp', 'postpartum hemorrhage', 'placenta previa'],
    },
    {
      'title': 'Regional Complications',
      'icon': Icons.healing_rounded,
      'color': Colors.purpleAccent,
      'keywords': ['epidural hematoma', 'post dural puncture', 'pdph', 'high spinal', 'total spinal'],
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
      'keywords': ['one lung ventilation', 'olv', 'hypoxic pulmonary vasoconstriction', 'hpv'],
    },
    {
      'title': "King's College Criteria",
      'icon': Icons.medical_services_rounded,
      'color': Colors.amber,
      'keywords': ['king', 'kings', 'acute liver failure', 'paracetamol toxicity'],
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
      'keywords': ['rcri', 'revised cardiac risk index', 'mets', 'cardiac risk', 'ischemic heart disease'],
    },
    {
      'title': 'Blood Transfusion & Coag',
      'icon': Icons.bloodtype_rounded,
      'color': Colors.red,
      'keywords': ['transfusion', 'massive transfusion', 'trali', 'taco', 'ffp', 'cryoprecipitate', 'teg', 'rotem'],
    },
    {
      'title': 'Pulmonary Function Tests',
      'icon': Icons.air_rounded,
      'color': Colors.lightBlueAccent,
      'keywords': ['pft', 'spirometry', 'flow volume loop', 'obstructive', 'restrictive', 'fev1'],
    },
    {
      'title': 'Acid-Base & ABG',
      'icon': Icons.science_rounded,
      'color': Colors.greenAccent,
      'keywords': ['abg', 'arterial blood gas', 'metabolic acidosis', 'respiratory alkalosis', 'anion gap', 'base excess'],
    },
    {
      'title': 'Airway Fire',
      'icon': Icons.local_fire_department_rounded,
      'color': Colors.deepOrangeAccent,
      'keywords': ['airway fire', 'laser surgery', 'ignition source', 'oxidizer', 'endotracheal tube fire', 'extinguish fire', 'saline', 'cautery'],
    },
    {
      'title': 'Neonatal Resuscitation',
      'icon': Icons.child_care_rounded,
      'color': Colors.pinkAccent,
      'keywords': ['neonatal resuscitation', 'nrp', 'apgar', 'newborn chest compressions', 'meconium aspiration', 'umbilical vein', 'newborn ventilation', 'fetal distress'],
    },
    {
      'title': 'Pain Management',
      'icon': Icons.healing_rounded,
      'color': Colors.purpleAccent,
      'keywords': ['pain management', 'pca', 'patient controlled analgesia', 'chronic pain', 'neuropathic pain', 'opioid tolerance', 'crps', 'complex regional pain syndrome', 'gabapentin'],
    },
    {
      'title': 'Regional Blocks',
      'icon': Icons.accessibility_new_rounded,
      'color': Colors.tealAccent,
      'keywords': ['regional block', 'brachial plexus', 'spinal anesthesia', 'epidural', 'bupivacaine', 'ropivacaine', 'local anesthetic toxicity', 'last', 'intralipid', 'nerve block', 'ultrasound guided'],
    },
    {
      'title': 'TURP Syndrome',
      'icon': Icons.water_drop_rounded,
      'color': Colors.blueGrey,
      'keywords': ['turp syndrome', 'transurethral resection', 'hyponatremia', 'glycine toxicity', 'fluid overload', 'visual disturbance', 'ammonia toxicity', 'irrigation fluid'],
    },
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Must Do MCQs'),
      ),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'High-Yield Topics',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Text(
              'Curated difficult topics that frequently appear in exams. Select a topic to generate a focused quiz.',
              style: TextStyle(color: Colors.grey.shade500),
            ),
            const SizedBox(height: 24),
            Expanded(
              child: GridView.builder(
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                  childAspectRatio: 1.1,
                ),
                itemCount: topics.length,
                itemBuilder: (context, index) {
                  final topic = topics[index];
                  return _buildTopicCard(context, topic, theme);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTopicCard(BuildContext context, Map<String, dynamic> topic, ThemeData theme) {
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => QuizScreen(
              bookTitle: topic['title'], // Re-using bookTitle to display as the title
              topicKeywords: List<String>.from(topic['keywords']),
              isMockExam: false,
            ),
          ),
        );
      },
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          color: theme.cardColor,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: (topic['color'] as Color).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  topic['icon'] as IconData,
                  color: topic['color'] as Color,
                  size: 32,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                topic['title'] as String,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
