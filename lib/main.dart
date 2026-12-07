import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'models/parking_record.dart';
import 'theme/app_theme.dart';
import 'screens/home_screen.dart';
import 'screens/scan_screen.dart';
import 'screens/history_screen.dart';
import 'utils/parking_formatters.dart';

void main() => runApp(const WonderlaParkingApp());

class WonderlaParkingApp extends StatelessWidget {
  const WonderlaParkingApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Wonderla Parking',
    debugShowCheckedModeBanner: false,
    theme: buildWonderlaTheme(),
    home: const ParkingHome(),
  );
}

class ParkingHome extends StatefulWidget {
  const ParkingHome({super.key});
  @override
  State<ParkingHome> createState() => _ParkingHomeState();
}

class _ParkingHomeState extends State<ParkingHome> {
  int tab = 0;
  List<ParkingRecord> records = [];
  bool loading = true;
  static const retentionKey = 'retention_days';
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final list = p.getStringList('parking_records') ?? [];
    var loaded = list
        .map((s) => ParkingRecord.fromJson(jsonDecode(s)))
        .toList();
    final days = p.getInt(retentionKey) ?? 90;
    if (days > 0) {
      final cutoff = DateTime.now().subtract(Duration(days: days));
      loaded.removeWhere((r) => r.time.isBefore(cutoff));
      await p.setStringList(
        'parking_records',
        loaded.map((r) => jsonEncode(r.toJson())).toList(),
      );
    }
    if (mounted) {
      setState(() {
        records = loaded..sort((a, b) => b.time.compareTo(a.time));
        loading = false;
      });
    }
  }

  Future<void> _save(ParkingRecord record) async {
    final p = await SharedPreferences.getInstance();
    await p.setStringList(
      'parking_backup',
      p.getStringList('parking_records') ?? [],
    );
    records.insert(0, record);
    await p.setStringList(
      'parking_records',
      records.map((r) => jsonEncode(r.toJson())).toList(),
    );
    if (mounted) setState(() => tab = 0);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          _topBar(),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : IndexedStack(
                    index: tab,
                    children: [
                      HomeScreen(records: records),
                      ScanScreen(
                        onSave: _save,
                        todayCount: records
                            .where((r) => sameDay(r.time, DateTime.now()))
                            .length,
                      ),
                      HistoryScreen(records: records),
                    ],
                  ),
          ),
        ],
      ),
    ),
    bottomNavigationBar: NavigationBar(
      selectedIndex: tab,
      onDestinationSelected: (v) => setState(() => tab = v),
      backgroundColor: Colors.white,
      indicatorColor: yellow.withValues(alpha: .35),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.local_parking_outlined),
          selectedIcon: Icon(Icons.local_parking),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.document_scanner_outlined),
          label: 'Scan',
        ),
        NavigationDestination(icon: Icon(Icons.history), label: 'History'),
      ],
    ),
  );
  Widget _topBar() => Container(
    color: navy,
    padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
    child: Row(
      children: [
        Image.asset(
          'assets/wonderla_logo.webp',
          width: 120,
          height: 52,
          fit: BoxFit.contain,
        ),
        const Spacer(),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(20),
          ),
          child: const Row(
            children: [
              Icon(Icons.circle, size: 8, color: yellow),
              SizedBox(width: 7),
              Text(
                'STAFF PORTAL',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
 