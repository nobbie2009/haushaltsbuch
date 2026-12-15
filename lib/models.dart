// Datenmodelle des Haushaltsbuchs. Alles wird als JSON lokal gespeichert.

double _d(Object? v) => v is num ? v.toDouble() : double.tryParse('$v') ?? 0;

class ExpenseCategory {
  ExpenseCategory({required this.id, required this.name, this.budget = 0, required this.color, this.icon = 'dots'});

  final String id;
  String name;

  /// Monatsbudget in Euro, 0 = kein Budget.
  double budget;
  int color;
  String icon;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'budget': budget, 'color': color, 'icon': icon};

  factory ExpenseCategory.fromJson(Map<String, dynamic> j) => ExpenseCategory(
    id: j['id'] as String,
    name: j['name'] as String,
    budget: _d(j['budget']),
    color: (j['color'] as num).toInt(),
    icon: (j['icon'] as String?) ?? 'dots',
  );
}

class Entry {
  Entry({
    required this.id,
    required this.date,
    required this.shop,
    required this.category,
    required this.amount,
    this.note = '',
    this.income = false,
    this.person,
    this.settled = false,
    this.netted = false,
    this.settledAt,
    this.lentHidden = false,
  });

  final String id;
  DateTime date;

  /// Geschäft bei Ausgaben, Herkunft bei Einnahmen.
  String shop;

  /// Kategorie-ID bei Ausgaben, Einnahme-Art (Name) bei Einnahmen.
  String category;
  double amount;
  String note;
  bool income;

  /// Für wen das Geld ausgelegt wurde (nur Ausgaben).
  String? person;
  bool settled;

  /// Durch Verrechnen erledigt.
  bool netted;

  /// Wann die Auslage als erledigt markiert wurde.
  DateTime? settledAt;

  /// Erledigte Auslage aus der Auslagen-Liste entfernt (der Kassenzettel bleibt).
  bool lentHidden;

  bool get isLent => !income && person != null && person!.isNotEmpty;

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': date.toIso8601String().substring(0, 10),
    'shop': shop,
    'category': category,
    'amount': amount,
    'note': note,
    'income': income,
    if (person != null) 'person': person,
    'settled': settled,
    if (netted) 'netted': true,
    if (settledAt != null) 'settledAt': settledAt!.toIso8601String(),
    if (lentHidden) 'lentHidden': true,
  };

  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
    id: j['id'] as String,
    date: DateTime.parse(j['date'] as String),
    shop: (j['shop'] as String?) ?? '',
    category: (j['category'] as String?) ?? '',
    amount: _d(j['amount']),
    note: (j['note'] as String?) ?? '',
    income: (j['income'] as bool?) ?? false,
    person: j['person'] as String?,
    settled: (j['settled'] as bool?) ?? false,
    netted: (j['netted'] as bool?) ?? false,
    settledAt: DateTime.tryParse('${j['settledAt'] ?? ''}'),
    lentHidden: (j['lentHidden'] as bool?) ?? false,
  );
}

/// Offener Ausgleich aus dem Teilen-Rechner.
class Debt {
  Debt({
    required this.id,
    required this.person,
    required this.amount,
    required this.owedToMe,
    required this.date,
    this.note = '',
    this.splitId,
    this.settled = false,
    this.netted = false,
    this.settledAt,
  });

  final String id;
  String person;
  double amount;

  /// true: die Person schuldet uns etwas. false: wir schulden ihr etwas.
  bool owedToMe;
  DateTime date;
  String note;
  String? splitId;
  bool settled;

  /// Durch Verrechnen erledigt.
  bool netted;
  DateTime? settledAt;

  Map<String, dynamic> toJson() => {
    'id': id,
    'person': person,
    'amount': amount,
    'owedToMe': owedToMe,
    'date': date.toIso8601String().substring(0, 10),
    'note': note,
    if (splitId != null) 'splitId': splitId,
    'settled': settled,
    if (netted) 'netted': true,
    if (settledAt != null) 'settledAt': settledAt!.toIso8601String(),
  };

  factory Debt.fromJson(Map<String, dynamic> j) => Debt(
    id: j['id'] as String,
    person: j['person'] as String,
    amount: _d(j['amount']),
    owedToMe: (j['owedToMe'] as bool?) ?? true,
    date: DateTime.parse(j['date'] as String),
    note: (j['note'] as String?) ?? '',
    splitId: j['splitId'] as String?,
    settled: (j['settled'] as bool?) ?? false,
    netted: (j['netted'] as bool?) ?? false,
    settledAt: DateTime.tryParse('${j['settledAt'] ?? ''}'),
  );
}

class Household {
  Household({required this.id, required this.name, this.me = false});

  final String id;
  String name;

  /// Der eigene Haushalt.
  bool me;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'me': me};

  factory Household.fromJson(Map<String, dynamic> j) =>
      Household(id: j['id'] as String, name: j['name'] as String, me: (j['me'] as bool?) ?? false);
}

class Person {
  Person({required this.id, required this.name, required this.household});

  final String id;
  String name;
  String household;

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'household': household};

  factory Person.fromJson(Map<String, dynamic> j) =>
      Person(id: j['id'] as String, name: j['name'] as String, household: j['household'] as String);
}

class SplitExpense {
  SplitExpense({
    required this.id,
    required this.title,
    required this.amount,
    required this.payer,
    required this.present,
  });

  final String id;
  String title;
  double amount;

  /// Haushalt, der bezahlt hat.
  String payer;

  /// Personen, die dabei waren.
  List<String> present;

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'amount': amount, 'payer': payer, 'present': present};

  factory SplitExpense.fromJson(Map<String, dynamic> j) => SplitExpense(
    id: j['id'] as String,
    title: j['title'] as String,
    amount: _d(j['amount']),
    payer: j['payer'] as String,
    present: List<String>.from(j['present'] as List),
  );
}

/// Eine gemeinsame Unternehmung, z. B. ein Urlaub.
class SplitEvent {
  SplitEvent({
    required this.id,
    required this.name,
    required this.created,
    List<String>? members,
    List<SplitExpense>? expenses,
    this.booked = false,
  }) : members = members ?? [],
       expenses = expenses ?? [];

  final String id;
  String name;
  DateTime created;
  List<String> members;
  List<SplitExpense> expenses;
  bool booked;

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'created': created.toIso8601String().substring(0, 10),
    'members': members,
    'expenses': expenses.map((e) => e.toJson()).toList(),
    'booked': booked,
  };

  factory SplitEvent.fromJson(Map<String, dynamic> j) => SplitEvent(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    created: DateTime.parse(j['created'] as String),
    members: List<String>.from((j['members'] as List?) ?? const []),
    expenses: ((j['expenses'] as List?) ?? const [])
        .map((e) => SplitExpense.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList(),
    booked: (j['booked'] as bool?) ?? false,
  );
}

class Transfer {
  Transfer(this.from, this.to, this.amount);

  final String from;
  final String to;
  final double amount;
}

class SplitResult {
  SplitResult({
    required this.households,
    required this.paid,
    required this.share,
    required this.balance,
    required this.transfers,
  });

  final List<Household> households;
  final Map<String, double> paid;
  final Map<String, double> share;
  final Map<String, double> balance;
  final List<Transfer> transfers;
}

/// Ein Eintrag in der Auslagen-Liste (aus Kassenzettel oder Teilen-Rechner).
class LentItem {
  LentItem({
    required this.person,
    required this.subtitle,
    required this.amount,
    required this.owedToMe,
    required this.settled,
    required this.date,
    required this.toggle,
    this.netted = false,
    this.settledAt,
    this.remove,
    this.groupLabel,
  });

  final String person;
  final String subtitle;
  final double amount;
  final bool owedToMe;
  final bool settled;
  final bool netted;
  final DateTime date;
  final void Function() toggle;
  final DateTime? settledAt;

  /// Entfernt den Posten aus den Auslagen. Null, solange noch etwas offen ist.
  final void Function()? remove;

  /// Bei Posten aus dem Teilen-Rechner: Name der Unternehmung (alle werden gemeinsam entfernt).
  final String? groupLabel;
}
