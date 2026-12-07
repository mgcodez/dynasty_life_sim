/// Occupations and schooling. Each career track is a ladder: you start at the
/// first rung and are promoted up it through good performance.
class Job {
  final String id;
  final String title;
  final String track;
  final int level; // 1 = entry rung
  final String description;
  final int salary; // gold per year
  final int prestigePerYear;
  final int rankMin;
  final int rankMax;
  final int minAge;

  /// Stat that drives performance and promotion in this job.
  final String stat;
  final int statMin;

  /// Credential (from schooling) required, if any.
  final String? credential;

  /// Yearly health cost of hard or dangerous work.
  final int strain;

  const Job({
    required this.id,
    required this.title,
    required this.track,
    required this.level,
    required this.description,
    required this.salary,
    required this.stat,
    this.prestigePerYear = 0,
    this.rankMin = 0,
    this.rankMax = 7,
    this.minAge = 14,
    this.statMin = 0,
    this.credential,
    this.strain = 0,
  });
}

class Program {
  final String id;
  final String name;
  final String description;
  final int years;
  final int costPerYear;
  final int minAge;
  final int maxAge;
  final int rankMin;
  final String stat;
  final int gainPerYear;
  final String credential;
  final String? requires; // credential needed to enrol
  final int statMin;
  final String statReq; // stat checked by statMin

  const Program({
    required this.id,
    required this.name,
    required this.description,
    required this.years,
    required this.costPerYear,
    required this.minAge,
    required this.maxAge,
    required this.stat,
    required this.gainPerYear,
    required this.credential,
    this.rankMin = 0,
    this.requires,
    this.statMin = 0,
    this.statReq = 'wits',
  });
}

const credentialNames = {
  'letters': 'Reading & writing',
  'latin': 'Latin & law',
  'scholar': 'University degree',
  'arms': 'Training at arms',
  'ordained': 'Holy orders',
};

const trackNames = {
  'farm': 'Farming',
  'craft': 'Craft guild',
  'trade': 'Trade',
  'church': 'The Church',
  'letters': 'Letters & learning',
  'arms': 'Arms',
  'court': 'Royal court',
};

const programs = <Program>[
  Program(id: 'parish_school', name: 'Parish school', description: 'Brother Anselm teaches letters to the village children. Bring your own candle.',
      years: 3, costPerYear: 2, minAge: 6, maxAge: 12, stat: 'wits', gainPerYear: 3, credential: 'letters'),
  Program(id: 'cathedral_school', name: 'Cathedral school', description: 'Latin, law and logic under the stern canons of the cathedral.',
      years: 4, costPerYear: 20, minAge: 10, maxAge: 20, rankMin: 2, stat: 'wits', gainPerYear: 4, credential: 'latin', requires: 'letters'),
  Program(id: 'university', name: 'University of Esterwyn', description: 'Lectures, debates, cheap wine and the finest minds of three kingdoms.',
      years: 4, costPerYear: 60, minAge: 15, maxAge: 35, stat: 'wits', gainPerYear: 5, credential: 'scholar', requires: 'latin', statMin: 50),
  Program(id: 'page_training', name: 'Page & squire training', description: 'Serve in a knight\'s household: polish armour, ride, fight, repeat.',
      years: 5, costPerYear: 10, minAge: 8, maxAge: 17, rankMin: 2, stat: 'strength', gainPerYear: 4, credential: 'arms'),
  Program(id: 'seminary', name: 'Seminary', description: 'Prayer, scripture and very early mornings. Leads to holy orders.',
      years: 3, costPerYear: 8, minAge: 14, maxAge: 30, stat: 'piety', gainPerYear: 5, credential: 'ordained', requires: 'letters', statMin: 40, statReq: 'piety'),
];

const jobs = <Job>[
  // Farming
  Job(id: 'farmhand', title: 'Farmhand', track: 'farm', level: 1, description: 'Ploughing, sowing, reaping. Repeat until dead.',
      salary: 4, stat: 'strength', rankMax: 2, minAge: 12, strain: 1),
  Job(id: 'ploughman', title: 'Ploughman', track: 'farm', level: 2, description: 'Trusted with the lord\'s oxen and the best fields.',
      salary: 8, stat: 'strength', rankMax: 2, strain: 1),
  Job(id: 'reeve', title: 'Village reeve', track: 'farm', level: 3, description: 'You organise the village\'s work and answer to the steward.',
      salary: 16, stat: 'charm', prestigePerYear: 1, rankMax: 3, statMin: 35),
  // Craft guild
  Job(id: 'journeyman', title: 'Journeyman', track: 'craft', level: 1, description: 'A qualified craftsman, paid by the day.',
      salary: 18, stat: 'wits', rankMin: 2, rankMax: 3),
  Job(id: 'master_craftsman', title: 'Master craftsman', track: 'craft', level: 2, description: 'Your own mark, your own apprentices.',
      salary: 38, stat: 'wits', rankMin: 2, rankMax: 3, statMin: 40),
  Job(id: 'guild_master', title: 'Guild master', track: 'craft', level: 3, description: 'You rule the guild: prices, quality and petty feuds.',
      salary: 75, stat: 'charm', prestigePerYear: 2, rankMin: 2, rankMax: 4, statMin: 45),
  // Trade
  Job(id: 'trader', title: 'Market trader', track: 'trade', level: 1, description: 'A stall, a loud voice and an eye for a bargain.',
      salary: 14, stat: 'charm', rankMin: 1, rankMax: 4),
  Job(id: 'merchant', title: 'Merchant', track: 'trade', level: 2, description: 'Wool, wine and wax, bought cheap and sold dear.',
      salary: 45, stat: 'wits', rankMin: 2, statMin: 40),
  Job(id: 'merchant_prince', title: 'Merchant prince', track: 'trade', level: 3, description: 'Your ships and ledgers span three kingdoms.',
      salary: 160, stat: 'wits', prestigePerYear: 2, rankMin: 2, statMin: 55),
  // Church
  Job(id: 'church_clerk', title: 'Church clerk', track: 'church', level: 1, description: 'Copying records and ringing bells at ungodly hours.',
      salary: 8, stat: 'piety', credential: 'letters'),
  Job(id: 'parish_priest', title: 'Parish priest', track: 'church', level: 2, description: 'Sermons, baptisms, burials and village gossip.',
      salary: 22, stat: 'piety', credential: 'ordained', minAge: 18),
  Job(id: 'abbot', title: 'Abbot', track: 'church', level: 3, description: 'Lord of a wealthy abbey and its many, many monks.',
      salary: 70, stat: 'piety', prestigePerYear: 2, credential: 'ordained', statMin: 55),
  Job(id: 'bishop', title: 'Bishop', track: 'church', level: 4, description: 'A prince of the Lantern Church. Kings ask your blessing.',
      salary: 220, stat: 'piety', prestigePerYear: 4, credential: 'ordained', statMin: 70, rankMin: 2),
  // Letters & learning
  Job(id: 'scribe', title: 'Scribe', track: 'letters', level: 1, description: 'Ink-stained fingers and other people\'s secrets.',
      salary: 12, stat: 'wits', credential: 'letters'),
  Job(id: 'notary', title: 'Notary', track: 'letters', level: 2, description: 'Contracts, wills and deeds. Nothing is legal without your seal.',
      salary: 35, stat: 'wits', credential: 'latin', statMin: 45),
  Job(id: 'royal_physician', title: 'Royal physician', track: 'letters', level: 3, description: 'Leeches, herbs and the monarch\'s life in your hands.',
      salary: 140, stat: 'wits', prestigePerYear: 3, credential: 'scholar', statMin: 60),
  // Arms
  Job(id: 'man_at_arms', title: 'Man-at-arms', track: 'arms', level: 1, description: 'A spear, a helmet and a lord to die for.',
      salary: 10, stat: 'strength', rankMax: 3, minAge: 16, strain: 2),
  Job(id: 'sergeant', title: 'Sergeant', track: 'arms', level: 2, description: 'You shout, the men march.',
      salary: 24, stat: 'strength', minAge: 18, statMin: 45, strain: 2),
  Job(id: 'captain', title: 'Captain of the guard', track: 'arms', level: 3, description: 'The castle\'s safety is your charge.',
      salary: 70, stat: 'strength', prestigePerYear: 1, statMin: 55, strain: 1, credential: 'arms'),
  Job(id: 'marshal', title: 'Marshal of the realm', track: 'arms', level: 4, description: 'You command the royal armies.',
      salary: 450, stat: 'strength', prestigePerYear: 5, rankMin: 4, statMin: 65, credential: 'arms', strain: 1),
  // Royal court
  Job(id: 'steward', title: 'Steward', track: 'court', level: 1, description: 'You run a great household: kitchens, rents and scandals.',
      salary: 90, stat: 'wits', rankMin: 3, minAge: 18, credential: 'letters'),
  Job(id: 'councillor', title: 'Royal councillor', track: 'court', level: 2, description: 'A seat at the monarch\'s table, and a target on your back.',
      salary: 420, stat: 'charm', prestigePerYear: 4, rankMin: 4, statMin: 50, credential: 'latin'),
  Job(id: 'chancellor', title: 'Lord Chancellor', track: 'court', level: 3, description: 'Second only to the crown. Every law passes through your hands.',
      salary: 1300, stat: 'wits', prestigePerYear: 8, rankMin: 5, statMin: 65, credential: 'latin'),
];

final jobById = {for (final j in jobs) j.id: j};
final programById = {for (final p in programs) p.id: p};

Job? nextJobInTrack(Job j) {
  for (final k in jobs) {
    if (k.track == j.track && k.level == j.level + 1) return k;
  }
  return null;
}
