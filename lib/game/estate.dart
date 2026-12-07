/// Things a house can own. Properties earn every year and pass down the
/// dynasty; possessions give a one-off boost and are kept as heirlooms.
class EstateItem {
  final String id;
  final String name;
  final String description;
  final bool property;
  final int cost;
  final int rankMin;
  final int max;
  final int incomePerYear;
  final int prestigePerYear;
  final int happinessPerYear;

  /// One-off effects when bought (stats and/or 'prestige').
  final Map<String, int> onBuy;

  /// Farm-type income suffers in famines.
  final bool farm;

  const EstateItem({
    required this.id,
    required this.name,
    required this.description,
    required this.property,
    required this.cost,
    required this.rankMin,
    this.max = 1,
    this.incomePerYear = 0,
    this.prestigePerYear = 0,
    this.happinessPerYear = 0,
    this.onBuy = const {},
    this.farm = false,
  });

  int get sellPrice => (cost * (property ? 0.7 : 0.5)).round();
}

const estateCatalog = <EstateItem>[
  // Properties: steady income that outlives you.
  EstateItem(id: 'farmland', name: 'Strip of farmland', description: 'A long strip of good soil. Earns a little every harvest.',
      property: true, cost: 40, rankMin: 1, max: 6, incomePerYear: 5, farm: true),
  EstateItem(id: 'cottage', name: 'Snug cottage', description: 'Your own roof, your own hearth. A happier home.',
      property: true, cost: 70, rankMin: 1, incomePerYear: 0, happinessPerYear: 2),
  EstateItem(id: 'workshop', name: 'Workshop', description: 'Tools, apprentices and steady trade in town.',
      property: true, cost: 180, rankMin: 2, max: 3, incomePerYear: 20),
  EstateItem(id: 'mill', name: 'Watermill', description: 'Every farmer for miles must grind their grain here, for a fee.',
      property: true, cost: 450, rankMin: 2, max: 2, incomePerYear: 48, farm: true),
  EstateItem(id: 'townhouse', name: 'Townhouse', description: 'A tall house on the market square. Rent, comfort and status.',
      property: true, cost: 700, rankMin: 2, incomePerYear: 25, prestigePerYear: 1, happinessPerYear: 2),
  EstateItem(id: 'vineyard', name: 'Vineyard', description: 'Sun-warmed slopes and casks of red. Lords pay well for good wine.',
      property: true, cost: 1200, rankMin: 3, max: 3, incomePerYear: 105, prestigePerYear: 1, farm: true),
  EstateItem(id: 'manor', name: 'Manor house', description: 'A great hall, stables and a deer park. Fit for a lord.',
      property: true, cost: 3000, rankMin: 4, max: 2, incomePerYear: 140, prestigePerYear: 3, happinessPerYear: 3),
  EstateItem(id: 'market_charter', name: 'Market charter', description: 'A royal licence to hold a weekly market. Tolls flow in.',
      property: true, cost: 5000, rankMin: 4, incomePerYear: 430, prestigePerYear: 2),
  EstateItem(id: 'fleet', name: 'Merchant fleet', description: 'Three cogs trading wool for silk across the narrow sea.',
      property: true, cost: 9000, rankMin: 4, incomePerYear: 850, prestigePerYear: 1),
  EstateItem(id: 'castle', name: 'Stone castle', description: 'Towers, a moat and a hundred banners. Nobody forgets a castle.',
      property: true, cost: 12000, rankMin: 5, incomePerYear: 200, prestigePerYear: 9, happinessPerYear: 2),

  // Possessions: a one-off boost, kept by the house as heirlooms.
  EstateItem(id: 'boots', name: 'Good leather boots', description: 'Dry feet at last. You feel like a new person.',
      property: false, cost: 8, rankMin: 0, onBuy: {'health': 2, 'happiness': 3}),
  EstateItem(id: 'fine_clothes', name: 'Fine clothes', description: 'Dyed wool, a silver clasp. People look twice.',
      property: false, cost: 40, rankMin: 1, onBuy: {'charm': 4, 'happiness': 2}),
  EstateItem(id: 'book_of_hours', name: 'Book of hours', description: 'Illuminated prayers and pictures of strange beasts.',
      property: false, cost: 70, rankMin: 2, onBuy: {'wits': 4, 'piety': 3}),
  EstateItem(id: 'warhorse', name: 'Destrier warhorse', description: 'A massive horse trained for battle and tourneys.',
      property: false, cost: 300, rankMin: 3, onBuy: {'strength': 3, 'prestige': 4}),
  EstateItem(id: 'plate_armour', name: 'Suit of plate armour', description: 'Steel from head to toe, fitted by a master armourer.',
      property: false, cost: 500, rankMin: 3, onBuy: {'health': 4, 'strength': 2, 'prestige': 4}),
  EstateItem(id: 'tapestry', name: 'Great tapestry', description: 'Your family\'s deeds woven in wool and gold thread.',
      property: false, cost: 800, rankMin: 4, onBuy: {'prestige': 8, 'happiness': 4}),
  EstateItem(id: 'holy_relic', name: 'Holy relic', description: 'A finger bone of a saint, in a jewelled box. Probably genuine.',
      property: false, cost: 1500, rankMin: 4, onBuy: {'piety': 10, 'prestige': 6}),
  EstateItem(id: 'sceptre', name: 'Jewelled sceptre', description: 'Gold, rubies and a not-very-subtle message to the crown.',
      property: false, cost: 6000, rankMin: 6, onBuy: {'prestige': 22}),
];

final estateById = {for (final e in estateCatalog) e.id: e};
