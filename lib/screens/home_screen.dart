import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/parking_record.dart';
import '../theme/app_theme.dart';
import '../utils/parking_formatters.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.records});
  final List<ParkingRecord> records;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _search = TextEditingController();

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  List<ParkingRecord> get _customers {
    final query = _search.text.toLowerCase().trim();
    return widget.records.where((record) {
      return record.name.toLowerCase().contains(query) ||
          record.phone.contains(query) ||
          record.plate.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _call(String phone) async {
    final uri = Uri(
      scheme: 'tel',
      path: phone.replaceAll(RegExp(r'[^0-9+]'), ''),
    );
    await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final customers = _customers;
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 14),
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Welcome, staff',
                      style: TextStyle(
                        color: navy,
                        fontSize: 25,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Customer list',
                      style: TextStyle(color: Colors.black54),
                    ),
                  ],
                ),
              ),
              CircleAvatar(
                backgroundColor: yellow.withValues(alpha: .4),
                child: const Icon(Icons.people_outline, color: navy),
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
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${customers.length} customers',
              style: TextStyle(
                color: navy.withValues(alpha: .6),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
        Expanded(
          child: customers.isEmpty
              ? Center(
                  child: Text(
                    widget.records.isEmpty
                        ? 'No customers yet. Scan a vehicle to add one.'
                        : 'No customers match your search.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: navy.withValues(alpha: .55)),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  itemCount: customers.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _CustomerCard(
                    record: customers[index],
                    onCall: () => _call(customers[index].phone),
                  ),
                ),
        ),
      ],
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({required this.record, required this.onCall});
  final ParkingRecord record;
  final VoidCallback onCall;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
    ),
    child: Row(
      children: [
        CircleAvatar(
          backgroundColor: blue.withValues(alpha: .1),
          child: const Icon(Icons.person_outline, color: blue),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                record.name,
                style: const TextStyle(
                  color: navy,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                record.phone,
                style: TextStyle(color: navy.withValues(alpha: .65)),
              ),
              const SizedBox(height: 6),
              Text(
                '${record.vehicleType}  •  ${record.plate}  •  ${formatDate(record.time)}',
                style: TextStyle(
                  color: navy.withValues(alpha: .55),
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
        IconButton.filled(
          onPressed: onCall,
          tooltip: 'Call customer',
          style: IconButton.styleFrom(
            backgroundColor: yellow,
            foregroundColor: navy,
          ),
          icon: const Icon(Icons.call),
        ),
      ],
    ),
  );
}
