/// Data ESC/POS untuk printer thermal.
List<int> escPosBytes(List<String> lines) => [
      0x1B, 0x40, // reset printer
      for (final line in lines) ...[
        for (final r in line.runes) r >= 32 && r < 127 ? r : 63,
        0x0A,
      ],
      0x0A, 0x0A, 0x0A,
      0x1D, 0x56, 0x42, 0x00, // potong kertas jika printer mendukung
    ];
