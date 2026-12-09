import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter_application_ood/features/warung/repositories/warung_repository.dart';

/// Ditampilkan saat daftar warung dari backend masih kosong: indikator
/// memuat, atau pesan galat + tombol "Coba lagi". Mengembalikan widget kosong
/// bila daftar warung sudah ada (tidak ada yang perlu ditampilkan).
class WarungLoadStatus extends StatelessWidget {
  const WarungLoadStatus({super.key});

  @override
  Widget build(BuildContext context) {
    final repo = WarungRepository.instance;
    return ListenableBuilder(
      listenable: repo,
      builder: (context, _) {
        if (repo.getAllWarungs().isNotEmpty) return const SizedBox.shrink();

        if (repo.isLoading || (repo.loadError == null && !repo.loadedFromApi)) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          );
        }

        final message =
            repo.loadError ?? 'Belum ada warung yang terdaftar di pasar.';
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.storefront_outlined,
                size: 40,
                color: Colors.grey,
              ),
              const SizedBox(height: 10),
              Text(
                message,
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF1E232A),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (repo.loadError != null) ...[
                const SizedBox(height: 6),
                TextButton(
                  onPressed: repo.loadFromApi,
                  child: const Text('Coba lagi'),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
