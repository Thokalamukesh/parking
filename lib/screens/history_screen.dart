import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../models/parking_record.dart';
import '../theme/app_theme.dart';
import '../utils/parking_formatters.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key, required this.records});
  final List<ParkingRecord> records;

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _search = TextEditingController();
  bool _todayOnly = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<ParkingRecord> get _matchingRecords {
    final query = _search.text.toLowerCase().trim();
    return widget.records.where((record) {
      final matchesDate = !_todayOnly || sameDay(record.time, DateTime.now());
      final matchesSearch =
          record.name.toLowerCase().contains(query) ||
          record.plate.toLowerCase().contains(query) ||
          record.vehicleType.toLowerCase().contains(query) ||
          record.phone.contains(query);
      return matchesDate && matchesSearch;
    }).toList();
  }

  Future<void> _shareCsv() async {
    final records = _matchingRecords;
    if (records.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('There are no records to export.')),
      );
      return;
    }

    final rows = <List<String>>[
      [
        'Name',
        'Mobile number',
        'Vehicle type',
        'Vehicle number',
        'Date',
        'Time',
      ],
      ...records.map(
        (record) => [
          record.name,
          record.phone,
          record.vehicleType,
          record.plate,
          formatDate(record.time),
          TimeOfDay.fromDateTime(record.time).format(context),
        ],
      ),
    ];
    String escapeCsv(String value) => '"${value.replaceAll('"', '""')}"';
    final csv = rows.map((row) => row.map(escapeCsv).join(',')).join('\r\n');
    final bytes = Uint8List.fromList([0xEF, 0xBB, 0xBF, ...utf8.encode(csv)]);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'text/csv',
            name: 'wonderla_parking_history.csv',
          ),
        ],
        text: 'Wonderla parking history',
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final records = _matchingRecords;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 22, 12, 14),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Parking history',
                      style: TextStyle(
                        color: navy,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'All saved vehicle entries',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
              IconButton.filled(
                onPressed: _shareCsv,
                tooltip: 'Share CSV',
                style: IconButton.styleFrom(
                  backgroundColor: yellow,
                  foregroundColor: navy,
                ),
                icon: const Icon(Icons.ios_share),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              hintText: 'Search name, mobile or plate',
              prefixIcon: Icon(Icons.search),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 6),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Today only'),
                selected: _todayOnly,
                onSelected: (value) => setState(() => _todayOnly = value),
                selectedColor: yellow,
              ),
              const Spacer(),
              Text(
                '${records.length} entries',
                style: TextStyle(color: navy.withValues(alpha: .6)),
              ),
            ],
          ),
        ),
        Expanded(
          child: records.isEmpty
              ? Center(
                  child: Text(
                    'No matching parking records.',
                    style: TextStyle(color: navy.withValues(alpha: .55)),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  itemCount: records.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) =>
                      _HistoryCard(record: records[index]),
                ),
        ),
      ],
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.record});
  final ParkingRecord record;

  @override
  Widget build(BuildContext context) => Card(
    color: Colors.white,
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  record.name,
                  style: const TextStyle(
                    color: navy,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: yellow.withValues(alpha: .35),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${record.vehicleType} · ${record.plate}',
                  style: const TextStyle(
                    color: navy,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 9),
          Text(
            record.phone,
            style: TextStyle(color: navy.withValues(alpha: .7)),
          ),
          const SizedBox(height: 5),
          Text(
            '${formatDate(record.time)}  •  ${TimeOfDay.fromDateTime(record.time).format(context)}',
            style: TextStyle(color: navy.withValues(alpha: .55), fontSize: 12),
          ),
        ],
      ),
    ),
  );
}
