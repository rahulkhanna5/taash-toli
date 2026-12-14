class CardGame {
  final String name;
  final String slug;
  final String players;
  final String aliases;
  final String objective;
  final String firstMove;
  final bool team;
  const CardGame(
    this.name,
    this.slug,
    this.players,
    this.aliases,
    this.objective,
    this.firstMove, {
    this.team = false,
  });

  String get cover => 'assets/covers/$slug.webp';
  bool matches(String query) =>
      '$name $aliases'.toLowerCase().contains(query.trim().toLowerCase());
}

const games = [
  CardGame(
    'Teen Patti',
    'teen-patti',
    '3–6',
    'three cards',
    'Make the strongest three-card hand at the table.',
    'Compare the ranks and suits of your three cards. Three of a kind beats a straight flush.',
  ),
  CardGame(
    'Poker',
    'poker',
    '2–9',
    'Texas Hold’em holdem hold em',
    'Make your best five-card hand using your two cards and the five shared cards.',
    'Look at your two private cards. When shared cards appear, look for pairs, runs, or five cards of one suit.',
  ),
  CardGame(
    'Thulla',
    'pabi',
    '3–8',
    'Bhabhi Bhabi Pabi Pabhi Papi Get Away Getaway',
    'Empty your hand before everyone else. If you run out of the lead suit, give someone a thulla.',
    'Also called Bhabhi or Pabi. The ace of spades opens, and the highest card in the lead suit risks picking up the pile.',
  ),
  CardGame(
    'Dehla Pakad',
    'dehla-pakad',
    '4',
    'Della Pakad catch the tens',
    'Help your partner capture more tens than the other team.',
    'Partners sit opposite each other. Follow the lead suit and remember which tens have appeared.',
    team: true,
  ),
  CardGame(
    'Call Break',
    'call-break',
    '4',
    'Lakdi Callbreak',
    'Predict how many tricks you can win, then try to reach that number.',
    'Count the strong cards in your hand before making your call. Spades are trump.',
  ),
  CardGame(
    'Indian Rummy',
    'indian-rummy',
    '2–6',
    'Paplu 13 card rummy',
    'Arrange your 13 cards into sets and sequences, including one pure sequence.',
    'Look for consecutive cards of the same suit. On your turn, draw one card and discard one.',
  ),
  CardGame(
    'Twenty-Nine',
    'twenty-nine',
    '4',
    'Twenty Nine 29',
    'Work with your partner to collect the card points your team bid for.',
    'Look for jacks and nines. These are the strongest cards in each suit.',
    team: true,
  ),
  CardGame(
    'Seep',
    'seep',
    '4',
    'Sweep Sip',
    'Collect scoring cards from the table. Clearing the whole table earns a sweep.',
    'Find a card in your hand that matches the value of one or more cards on the table.',
    team: true,
  ),
  CardGame(
    'Court Piece',
    'court-piece',
    '4',
    'Rang Rung Coat Pees',
    'Work with your partner to win at least seven of the thirteen tricks.',
    'The trump chooser looks at the first five cards and names the trump suit.',
    team: true,
  ),
  CardGame(
    'Teen Do Panch',
    'teen-do-panch',
    '3',
    '3-2-5 325 3 2 5',
    'Three players try to win their own target of three, two, or five tricks.',
    'Check your target. The player aiming for five chooses the trump suit and leads.',
  ),
];
