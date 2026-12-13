
import 'dart:async';

import 'package:flutter/material.dart';
import '../../services/clinic_service.dart';
import '../../models/doctor.dart';
import 'doctor_detail_screen.dart';

class DoctorsScreen extends StatefulWidget {
  const DoctorsScreen({super.key, this.initialSpecialty = 'Tất cả'});

  final String initialSpecialty;

  @override
  State<DoctorsScreen> createState() => _DoctorsScreenState();
}

class _DoctorsScreenState extends State<DoctorsScreen> {
  final Color primaryColor = const Color(0xFF2196F3);
  final TextEditingController searchController = TextEditingController();

  String searchText = '';
  late String selectedSpecialty = widget.initialSpecialty;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshDirectory());
  }

  Future<void> _refreshDirectory() async {
    try {
      await ClinicService.instance.refresh();
      if (mounted) setState(() {});
    } on ClinicException catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error.message)),
      );
    }
  }

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  List<Doctor> get filteredDoctors {
    return ClinicService.instance.doctors.where((doctor) {
      final matchesSearch =
          doctor.fullName.toLowerCase().contains(searchText.toLowerCase()) ||
              doctor.specialty.toLowerCase().contains(searchText.toLowerCase());

      final matchesSpecialty = selectedSpecialty == 'Tất cả' ||
          doctor.specialty == selectedSpecialty;

      return matchesSearch && matchesSpecialty;
    }).toList();
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F8FF),

      appBar: AppBar(
        title: const Text(
          'Danh sách bác sĩ',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFF4F8FF),
        elevation: 0,
      ),


      body: Column(
        children: [
          // Ô tìm kiếm
          Padding(
            padding: const EdgeInsets.all(16),
            child: TextField(
              controller: searchController,
              onChanged: (value) {
                setState(() {
                  searchText = value;
                });
              },
              decoration: InputDecoration(
                hintText: 'Tìm kiếm theo tên hoặc chuyên khoa...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(15),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),

          // Bộ lọc chuyên khoa
          SizedBox(
            height: 42,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: [
                'Tất cả',
                ...ClinicService.instance.specialties,
              ].map((specialty) {
                final isSelected = selectedSpecialty == specialty;

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text(specialty),
                    selected: isSelected,
                    selectedColor: primaryColor,
                    backgroundColor: Colors.white,
                    labelStyle: TextStyle(
                      color: isSelected ? Colors.white : Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                    onSelected: (selected) {
                      setState(() {
                        selectedSpecialty = specialty;
                      });
                    },
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 15),

          // Danh sách bác sĩ
          Expanded(
            child: filteredDoctors.isEmpty
                ? const Center(
              child: Text(
                'Không tìm thấy bác sĩ phù hợp',
                style: TextStyle(
                  color: Colors.black54,
                  fontSize: 15,
                ),
              ),
            )
                : ListView.builder(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: filteredDoctors.length,
              itemBuilder: (context, index) {
                final Doctor doctor = filteredDoctors[index];

                return InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DoctorDetailScreen(
                          doctor: doctor,
                        ),
                      ),
                    );
                  },
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 15),
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 35,
                          backgroundColor: primaryColor.withValues(alpha: 0.12),
                          child: Icon(
                            Icons.person,
                            size: 40,
                            color: primaryColor,
                          ),
                        ),

                        const SizedBox(width: 15),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                doctor.fullName,
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                [
                                  doctor.position.label,
                                  if (doctor.degree.isNotEmpty) doctor.degree,
                                ].join(' · '),
                                style: const TextStyle(
                                  color: Colors.black54,
                                  fontSize: 13,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                doctor.specialty,
                                style: TextStyle(
                                  color: primaryColor,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),

                              const SizedBox(height: 5),

                              Text(
                                doctor.experience,
                                style: const TextStyle(fontSize: 12),
                              ),

                              const SizedBox(height: 5),

                              Row(
                                children: [
                                  const Icon(
                                    Icons.star,
                                    color: Colors.orange,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 4),
                                  Flexible(
                                    child: Text(
                                      doctor.ratingLabel,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),

    );
  }

}
