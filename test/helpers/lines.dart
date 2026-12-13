/// Liste de lignes écrite « a, b, c » dans les tests (aucune ligne de test
/// ne contient de virgule).
List<String> lines(String text) => [
      for (final part in text.split(','))
        if (part.trim().isNotEmpty) part.trim(),
    ];
