/// Bilingual Roman (English) <-> Devanagari (Hindi) fuzzy name matcher.
/// Zero external dependencies — optimized for UP Bhulekh owner, father,
/// village, registry, and court-record names.
///
/// Examples that match:
///  - "Asgar Ali"     <-> "असगर अली"
///  - "Mo Moosa"      <-> "मो० मूसा" / "मो. मूसा"
///  - "Maqsood Ahmad" <-> "मकसूद अहमद"
///  - "Abdul Rauf"    <-> "अब्दुल रऊफ" / "अ० रऊफ"
///  - "Ram Kumar"     <-> "राम कुमार"
///  - "Kansapatti"    <-> "कंसा पट्टी"
library hindi_matcher;

class HindiMatcher {
  HindiMatcher._();

  static const Map<int, String> _devanagariDigits = {
    0x0966: '0',
    0x0967: '1',
    0x0968: '2',
    0x0969: '3',
    0x096A: '4',
    0x096B: '5',
    0x096C: '6',
    0x096D: '7',
    0x096E: '8',
    0x096F: '9',
  };

  static const Map<int, String> _independentVowels = {
    0x0904: 'a',
    0x0905: 'a',
    0x0906: 'a',
    0x0907: 'i',
    0x0908: 'i',
    0x0909: 'u',
    0x090A: 'u',
    0x090B: 'r',
    0x090D: 'e',
    0x090E: 'e',
    0x090F: 'e',
    0x0910: 'ai',
    0x0911: 'o',
    0x0912: 'o',
    0x0913: 'o',
    0x0914: 'au',
    0x0972: 'a',
  };

  static const Map<int, String> _matras = {
    0x093E: 'a',
    0x093F: 'i',
    0x0940: 'i',
    0x0941: 'u',
    0x0942: 'u',
    0x0943: 'r',
    0x0944: 'r',
    0x0945: 'e',
    0x0946: 'e',
    0x0947: 'e',
    0x0948: 'ai',
    0x0949: 'o',
    0x094A: 'o',
    0x094B: 'o',
    0x094C: 'au',
  };

  static const Map<int, String> _consonants = {
    0x0915: 'k',
    0x0916: 'kh',
    0x0917: 'g',
    0x0918: 'gh',
    0x0919: 'n',
    0x091A: 'ch',
    0x091B: 'ch',
    0x091C: 'j',
    0x091D: 'jh',
    0x091E: 'n',
    0x091F: 't',
    0x0920: 'th',
    0x0921: 'd',
    0x0922: 'dh',
    0x0923: 'n',
    0x0924: 't',
    0x0925: 'th',
    0x0926: 'd',
    0x0927: 'dh',
    0x0928: 'n',
    0x0929: 'n',
    0x092A: 'p',
    0x092B: 'f',
    0x092C: 'b',
    0x092D: 'bh',
    0x092E: 'm',
    0x092F: 'y',
    0x0930: 'r',
    0x0931: 'r',
    0x0932: 'l',
    0x0933: 'l',
    0x0934: 'l',
    0x0935: 'v',
    0x0936: 'sh',
    0x0937: 'sh',
    0x0938: 's',
    0x0939: 'h',
    // Precomposed nukta letters
    0x0958: 'k', // क़
    0x0959: 'kh', // ख़
    0x095A: 'g', // ग़
    0x095B: 'j', // ज़
    0x095C: 'd', // ड़
    0x095D: 'dh', // ढ़
    0x095E: 'f', // फ़
    0x095F: 'y', // य़
  };

  /// Returns true if the string contains any Devanagari Unicode character.
  static bool containsDevanagari(String input) {
    for (final r in input.runes) {
      if (r >= 0x0900 && r <= 0x097F) return true;
    }
    return false;
  }

  /// Normalizes punctuation, Devanagari digits, and whitespace.
  /// Treats Devanagari zero (०, U+0966) as an abbreviation dot when it follows
  /// a Devanagari letter (common in UP Bhulekh: "मो० मूसा", "अ० रऊफ").
  static String normalizeRaw(String input) {
    final runes = input.toLowerCase().runes.toList();
    final buf = StringBuffer();
    for (int i = 0; i < runes.length; i++) {
      final r = runes[i];
      if (r == 0x0966) {
        final prev = i > 0 ? runes[i - 1] : 0;
        final prevIsDevanagariLetter = prev >= 0x0904 && prev <= 0x095F;
        buf.write(prevIsDevanagariLetter ? ' ' : '0');
        continue;
      }
      final d = _devanagariDigits[r];
      if (d != null) {
        buf.write(d);
      } else if (r == 0x0970 || r == 0x0964 || r == 0x0965) {
        // Devanagari abbreviation sign (॰), danda (।), double danda (॥)
        buf.write(' ');
      } else if (r == 0x093C || r == 0x200C || r == 0x200D) {
        // Nukta, ZWNJ, ZWJ — ignore for fuzzy matching
      } else if ((r >= 0x0900 && r <= 0x097F) ||
          (r >= 0x61 && r <= 0x7A) ||
          (r >= 0x30 && r <= 0x39)) {
        buf.writeCharCode(r);
      } else {
        buf.write(' ');
      }
    }
    return buf.toString().replaceAll(RegExp(r'\s+'), ' ').trim();
  }

  /// Transliterates Devanagari text into a normalized Roman phonetic string.
  static String toRomanPhonetic(String input) {
    final cleaned = normalizeRaw(input);
    final runes = cleaned.runes.toList();
    final out = StringBuffer();

    for (int i = 0; i < runes.length; i++) {
      final r = runes[i];
      if (r == 0x20) {
        out.write(' ');
        continue;
      }
      if (r >= 0x30 && r <= 0x39) {
        out.writeCharCode(r);
        continue;
      }
      if (r >= 0x61 && r <= 0x7A) {
        out.writeCharCode(r);
        continue;
      }
      final iv = _independentVowels[r];
      if (iv != null) {
        out.write(iv);
        continue;
      }
      final c = _consonants[r];
      if (c != null) {
        out.write(c);
        final next = (i + 1 < runes.length) ? runes[i + 1] : 0;
        if (next == 0x094D) {
          // Virama / halant: suppress inherent 'a'
          i++;
        } else if (_matras.containsKey(next)) {
          // Explicit vowel matra handles the vowel
        } else if (next == 0x20 || next == 0) {
          // End of word: schwa deletion in Hindi (राम -> ram, असगर -> asgr)
        } else {
          out.write('a');
        }
        continue;
      }
      final m = _matras[r];
      if (m != null) {
        out.write(m);
        continue;
      }
      if (r == 0x0901 || r == 0x0902) {
        // Chandrabindu / Anusvara
        out.write('n');
        continue;
      }
      if (r == 0x0903) {
        out.write('h');
        continue;
      }
    }

    final words = out
        .toString()
        .split(' ')
        .where((w) => w.isNotEmpty)
        .map(foldToken)
        .where((w) => w.isNotEmpty);
    return words.join(' ');
  }

  /// Accurate folding that preserves 'ch'/'kh'/'gh'/'sh'/'th'/'dh'/'bh'.
  static String foldToken(String input) {
    var s = input.toLowerCase().trim();
    if (s.isEmpty) return '';
    // Protect 'ch' first so 'c' -> 'k' does not corrupt it.
    s = s.replaceAll('chh', '\u0001');
    s = s.replaceAll('ch', '\u0001');
    s = s.replaceAll('ph', 'f');
    s = s.replaceAll('gh', 'g');
    s = s.replaceAll('kh', 'k');
    s = s.replaceAll('th', 't');
    s = s.replaceAll('dh', 'd');
    s = s.replaceAll('bh', 'b');
    s = s.replaceAll('jh', 'j');
    s = s.replaceAll('sh', 's');
    s = s.replaceAll('q', 'k');
    s = s.replaceAll('z', 'j');
    s = s.replaceAll('w', 'v');
    s = s.replaceAll('x', 'ks');
    s = s.replaceAll('c', 'k');
    s = s.replaceAll('\u0001', 'c');
    // Normalize common long vowels
    s = s.replaceAll('oo', 'u');
    s = s.replaceAll('ee', 'i');
    s = s.replaceAll('aa', 'a');
    s = s.replaceAll('ou', 'u');
    s = s.replaceAll('au', 'o');
    s = s.replaceAll('ai', 'e');
    s = s.replaceAll('ei', 'e');
    s = s.replaceAll('ey', 'e');
    s = s.replaceAll('iy', 'i');
    // Collapse repeated consecutive letters (e.g. 'mohammad' -> 'mohamad', 'ali' -> 'ali')
    s = s.replaceAllMapped(RegExp(r'([a-z0-9])\1+'), (m) => m.group(1)!);
    return s;
  }

  /// Strips internal vowels after the initial letter for strong fuzzy matching
  /// (e.g. "asgar" -> "asgr", "असगर" -> "asgr", "maqsood" -> "mksd", "मकसूद" -> "mksd").
  static String consonantSkeleton(String input) {
    final roman = containsDevanagari(input) ? toRomanPhonetic(input) : input;
    final clean = normalizeRaw(roman);
    final parts = clean.split(' ').where((p) => p.isNotEmpty).toList();
    final out = <String>[];
    for (final p in parts) {
      if (RegExp(r'^\d+$').hasMatch(p)) {
        out.add(p);
        continue;
      }
      final f = foldToken(p);
      if (f.isEmpty) continue;
      final buf = StringBuffer();
      for (int i = 0; i < f.length; i++) {
        final ch = f[i];
        // Strip internal/trailing vowels and weak 'h' (e.g. ahmad/ahmed -> amd/ahmd)
        if (i == 0) {
          buf.write(ch);
        } else if (ch == 'a' || ch == 'e' || ch == 'i' || ch == 'o' || ch == 'u' || ch == 'y') {
          continue;
        } else if (ch == 'h' && i == f.length - 1) {
          continue;
        } else {
          buf.write(ch);
        }
      }
      final sk = buf.toString().replaceAllMapped(RegExp(r'([a-z])\1+'), (m) => m.group(1)!);
      if (sk.isNotEmpty) out.add(sk);
    }
    return out.join(' ');
  }

  /// Builds phonetic token list for any Hindi or English string.
  static List<String> _phoneticTokens(String input) {
    final roman = containsDevanagari(input) ? toRomanPhonetic(input) : input;
    return normalizeRaw(roman)
        .split(' ')
        .where((p) => p.isNotEmpty)
        .map(foldToken)
        .where((p) => p.isNotEmpty)
        .toList();
  }

  /// Computes a normalized phonetic string (preserving 'ch' properly).
  static String toPhoneticKey(String input) => _phoneticTokens(input).join(' ');

  /// Expands common UP land-record abbreviations so "mo" matches "मो", "mohd", "मोहम्मद" etc.
  static bool _matchesAlias(String qToken, String tToken) {
    const groups = [
      {'m', 'mo', 'md', 'mhd', 'mohd', 'mohamad', 'muhamad', 'muhammad'},
      {'a', 'ab', 'abd', 'abdul', 'abdl'},
      {'s', 'sh', 'sr', 'sri', 'shri'},
      {'sm', 'smt', 'srimati'},
      {'sv', 'late', 'svargiy'},
      {'k', 'km', 'kum', 'kumar'},
      {'p', 'pr', 'prasad', 'prsd'},
    ];
    for (final g in groups) {
      if (g.contains(qToken) && g.contains(tToken)) return true;
    }
    return false;
  }

  /// Scores how well [query] matches [target] (0 = no match, higher = stronger match).
  static int matchScore(String query, String primary, {String secondary = ''}) {
    final qRaw = normalizeRaw(query);
    if (qRaw.isEmpty) return 1;

    final pRaw = normalizeRaw(primary);
    final sRaw = normalizeRaw(secondary);
    final combinedRaw = '$pRaw $sRaw'.trim();

    // 1. Exact / substring match in raw script (fastest & highest priority)
    if (pRaw == qRaw) return 1000;
    if (pRaw.startsWith(qRaw)) return 900;
    if (pRaw.contains(qRaw)) return 800;
    if (sRaw.isNotEmpty && sRaw.contains(qRaw)) return 700;

    // 2. Joined no-space match ("kansapatti" <-> "कंसा पट्टी")
    final qNoSpace = qRaw.replaceAll(' ', '');
    final pRomanJoined = toPhoneticKey(primary).replaceAll(' ', '');
    final qRomanJoined = toPhoneticKey(query).replaceAll(' ', '');
    if (qRomanJoined.isNotEmpty) {
      if (pRomanJoined == qRomanJoined) return 850;
      if (pRomanJoined.startsWith(qRomanJoined)) return 760;
      if (pRomanJoined.contains(qRomanJoined)) return 720;
    }

    // 3. Token-by-token bilingual phonetic + consonant skeleton matching
    final qRawTokens = qRaw.split(' ').where((e) => e.isNotEmpty).toList();
    final qPhonTokens = _phoneticTokens(query);
    final qSkelTokens = consonantSkeleton(query).split(' ').where((e) => e.isNotEmpty).toList();

    final targetRawTokens = combinedRaw.split(' ').where((e) => e.isNotEmpty).toList();
    final targetPhonTokens = _phoneticTokens('$primary $secondary');
    final targetSkelTokens =
        consonantSkeleton('$primary $secondary').split(' ').where((e) => e.isNotEmpty).toList();

    if (qPhonTokens.isEmpty && qRawTokens.isEmpty) return 0;

    int totalScore = 0;
    final primarySkelJoined = consonantSkeleton(primary).replaceAll(' ', '');
    final querySkelJoined = consonantSkeleton(query).replaceAll(' ', '');

    if (querySkelJoined.length >= 3 && primarySkelJoined == querySkelJoined) {
      return 680;
    }
    if (querySkelJoined.length >= 4 && primarySkelJoined.contains(querySkelJoined)) {
      return 620;
    }

    final tokenCount = qPhonTokens.length;
    for (int i = 0; i < tokenCount; i++) {
      final qRawTok = i < qRawTokens.length ? qRawTokens[i] : '';
      final qPhonTok = qPhonTokens[i];
      final qSkelTok = i < qSkelTokens.length ? qSkelTokens[i] : qPhonTok;

      int best = 0;
      // Direct raw token match
      for (final t in targetRawTokens) {
        if (t == qRawTok) {
          best = 140;
          break;
        }
        if (qRawTok.length >= 2 && t.startsWith(qRawTok)) {
          if (best < 120) best = 120;
        }
      }
      // Phonetic token match
      if (best < 110) {
        for (final t in targetPhonTokens) {
          if (t == qPhonTok) {
            best = 110;
            break;
          }
          if (qPhonTok.length >= 2 && t.startsWith(qPhonTok)) {
            if (best < 95) best = 95;
          } else if (qPhonTok.length >= 3 && t.contains(qPhonTok)) {
            if (best < 80) best = 80;
          } else if (_matchesAlias(qPhonTok, t)) {
            if (best < 90) best = 90;
          }
        }
      }
      // Consonant skeleton match (strongest fallback for Hindi<->English spellings)
      if (best < 75 && qSkelTok.isNotEmpty) {
        for (final t in targetSkelTokens) {
          if (t == qSkelTok) {
            best = 75;
            break;
          }
          if (qSkelTok.length >= 2 && t.startsWith(qSkelTok)) {
            if (best < 65) best = 65;
          } else if (qSkelTok.length >= 3 && t.contains(qSkelTok)) {
            if (best < 55) best = 55;
          }
        }
      }
      if (best == 0 && qNoSpace.length >= 3 && !combinedRaw.contains(qNoSpace)) {
        return 0;
      }
      totalScore += best;
    }

    return totalScore;
  }

  /// Convenience boolean check across one or more fields.
  static bool matches(String query, String primary, {String secondary = ''}) {
    return matchScore(query, primary, secondary: secondary) > 0;
  }
}
