/// Every balance number lives here so the game can be tuned in one place.
class Tuning {
  static const ranks = ['Serf', 'Peasant', 'Freeman', 'Knight', 'Lord', 'Count', 'Duke', 'King'];
  static const rankKing = 7;
  static const ranksFemale = ['Serf', 'Peasant', 'Freewoman', 'Dame', 'Lady', 'Countess', 'Duchess', 'Queen'];

  /// Rank as shown for a person of [sex] ('m' or 'f').
  static String rankTitle(int rank, String sex) => sex == 'f' ? ranksFemale[rank] : ranks[rank];

  /// Gold earned each year at each rank (adults only).
  static const incomeByRank = [3, 8, 25, 70, 220, 600, 1500, 4000];

  /// House prestige earned each year at each rank.
  static const prestigeByRank = [0, 0, 1, 1, 2, 3, 5, 8];

  /// Treasury a new dynasty starts with, by starting rank.
  static const startGoldByRank = [5, 15, 60, 150, 500, 1500, 4000, 10000];

  /// Starting rank weights for a brand-new dynasty.
  static const startRankWeights = [50, 40, 10];

  /// Share of the treasury that reaches the heir (the rest goes to death duties).
  static const inheritanceShare = 0.85;

  static const actionsChild = 1; // ages 6-13
  static const actionsAdult = 3; // ages 14+
  static const actionsMinAge = 6;
  static const adultAge = 16;

  static const defaultCooldown = 10;

  /// Yearly death chance before the health modifier.
  static double baseMortality(int age) {
    if (age < 5) return 0.012;
    if (age < 15) return 0.003;
    if (age < 40) return 0.004;
    var p = 0.004;
    for (var a = 40; a < age; a++) {
      p *= 1.095;
    }
    return p.clamp(0, 0.6);
  }

  static double healthFactor(int health) => (1 + (50 - health) / 22).clamp(0.25, 5.0);

  /// Yearly health loss from age.
  static int healthDecay(int age) {
    if (age < 35) return 0;
    if (age < 50) return 1;
    if (age < 65) return 2;
    if (age < 75) return 3;
    return 4;
  }

  static const plagueMortality = 0.03;
  static const warStartChance = 0.07;
  static const plagueStartChance = 0.035;
  static const famineStartChance = 0.05;

  /// Royal decrees a reigning monarch may issue each year (on top of actions).
  static const decreesPerYear = 2;

  /// Reign meters (lords' loyalty, people's love) when a new reign begins.
  static const reignStart = 55;

  /// Below this, the lords may rise against the crown / the people may revolt.
  static const reignDanger = 25;

  /// At or above this, the crown reaps the rewards (tribute, joy, renown).
  static const reignGlory = 75;

  /// Gold to honour an ancestor with a feast, and to raise a stone effigy, by rank.
  static int memorialFeastCost(int rank) => (incomeByRank[rank] ~/ 2).clamp(5, 2000);
  static int effigyCost(int rank) => (incomeByRank[rank] * 2).clamp(40, 8000);

  /// Passive yearly chance a married couple has a child.
  static const passiveBirthChance = 0.17;
  static const fertileMin = 16;
  static const fertileMax = 44;
}
