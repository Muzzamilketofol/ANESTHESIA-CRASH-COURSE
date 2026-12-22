import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'cache_service.dart';
import 'dashboard_screen.dart';
import 'library_config.dart';
import 'waiting_room_screen.dart';

final portal = FirebaseFirestore.instance
    .collection('mcq_volumes')
    .doc('_portal');
final grants = portal.collection('access');
final edits = portal.collection('edits');
const server = GetOptions(source: Source.server);

class PortalHome extends StatefulWidget {
  final String uid;
  const PortalHome(this.uid, {super.key});
  @override
  State<PortalHome> createState() => _PortalState();
}

class _PortalState extends State<PortalHome> {
  late final admin = FirebaseFirestore.instance
      .collection('admin_users')
      .doc(widget.uid)
      .snapshots(includeMetadataChanges: true);
  late final access = grants
      .doc(widget.uid)
      .snapshots(includeMetadataChanges: true);
  Future<void>? loading;
  bool entered = false;
  Future<void> load() async {
    if (!CacheService.managed) {
      await CacheService.downloadDatabaseBundle();
    } else {
      await CacheService.reloadEdits();
    }
    await loadLibraryConfig();
    if (mounted && FirebaseAuth.instance.currentUser?.uid == widget.uid) {
      // Optional usage signal, never used to determine privileges.
      FirebaseFirestore.instance
          .collection('users')
          .doc(widget.uid)
          .set({
            'lastStudyOpen': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true))
          .catchError((_) {});
    }
  }

  Widget wait({bool error = false}) => Scaffold(
    body: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!error) const CircularProgressIndicator(),
          const SizedBox(height: 20),
          Text(
            error
                ? 'Could not load your library. Check your connection.'
                : 'Preparing your question bank…',
            textAlign: TextAlign.center,
          ),
          if (error)
            TextButton(
              onPressed: () => setState(() => loading = load()),
              child: const Text('Retry'),
            ),
          TextButton(
            onPressed: () => FirebaseAuth.instance.signOut(),
            child: const Text('Sign out'),
          ),
        ],
      ),
    ),
  );
  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: admin,
    builder: (context, a) => StreamBuilder(
      stream: access,
      builder: (context, g) {
        final ok =
            !a.hasError &&
            !g.hasError &&
            ((a.data?.exists == true && !a.data!.metadata.isFromCache) ||
                (g.data?.data()?['approved'] == true &&
                    !g.data!.metadata.isFromCache &&
                    !g.data!.metadata.hasPendingWrites));
        if (!ok) {
          if (entered) {
            entered = false;
            loading = null;
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted)
                Navigator.of(context).popUntil((route) => route.isFirst);
            });
          }
          if (a.hasError || g.hasError) return wait(error: true);
          if (!a.hasData || !g.hasData) return wait();
          return const WaitingRoomScreen();
        }
        entered = true;
        return FutureBuilder(
          future: loading ??= load(),
          builder: (_, state) {
            if (state.hasError) return wait(error: true);
            if (state.connectionState != ConnectionState.done) return wait();
            return const DashboardScreen();
          },
        );
      },
    ),
  );
}
