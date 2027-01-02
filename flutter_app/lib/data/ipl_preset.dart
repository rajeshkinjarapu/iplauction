import '../models/auction_models.dart';

class AuctionModePreset {
  final String id;
  final String label;
  final String shortDesc;
  final int purse;
  final int minSquad;
  final int maxSquad;
  final int maxOverseas;
  final String currencyMode;

  const AuctionModePreset({
    required this.id,
    required this.label,
    required this.shortDesc,
    required this.purse,
    required this.minSquad,
    required this.maxSquad,
    required this.maxOverseas,
    required this.currencyMode,
  });
}

class IplPreset {
  static const Map<String, String> teamSlogans = {
    'MI': 'One Family!',
    'CSK': 'Whistle Podu!',
    'RCB': 'Play Bold!',
    'KKR': 'Korbo Lorbo Jeetbo Re!',
    'DC': 'Roar Machaa!',
    'PBKS': 'Sadda Punjab!',
    'RR': 'Halla Bol!',
    'SRH': 'Orange Army!',
    'GT': 'Aava De!',
    'LSG': 'Gazab Andaz!',
  };

  static const List<AuctionModePreset> modes = [
    AuctionModePreset(
      id: 'MEGA',
      label: 'IPL Mega',
      shortDesc: '₹120 Cr • 3 Retained • ₹77 Cr Left',
      purse: 12000,
      minSquad: 15,
      maxSquad: 18,
      maxOverseas: 8,
      currencyMode: 'LAKHS',
    ),
    AuctionModePreset(
      id: 'CLASSIC_11',
      label: '11-Classic',
      shortDesc: '₹90 Cr • 3 Retained • ₹47 Cr Left',
      purse: 9000,
      minSquad: 11,
      maxSquad: 11,
      maxOverseas: 4,
      currencyMode: 'LAKHS',
    ),
    AuctionModePreset(
      id: 'SPRINT_5',
      label: '5-Sprint',
      shortDesc: '₹60 Cr • 1 Captain • ₹42 Cr Left',
      purse: 6000,
      minSquad: 5,
      maxSquad: 5,
      maxOverseas: 2,
      currencyMode: 'LAKHS',
    ),
    AuctionModePreset(
      id: 'CUSTOM',
      label: 'Local Cup',
      shortDesc: 'Custom Teams & Pool',
      purse: 5000,
      minSquad: 6,
      maxSquad: 15,
      maxOverseas: 15,
      currencyMode: 'POINTS',
    ),
  ];

  // Fixed 3 retained players per team (₹18 + ₹14 + ₹11 = ₹43 Cr deducted from ₹120 Cr -> ₹77 Cr left)
  static const Map<String, List<(String, int)>> miniRetentions = {
    'RCB': [('Virat Kohli', 1800), ('Rajat Patidar', 1400), ('Josh Hazlewood', 1100)],
    'PBKS': [('Shreyas Iyer', 1800), ('Hardik Pandya', 1400), ('Marcus Stoinis', 1100)],
    'CSK': [('Ruturaj Gaikwad', 1800), ('Sanju Samson', 1400), ('Shivam Dube', 1100)],
    'MI': [('Jasprit Bumrah', 1800), ('Suryakumar Yadav', 1400), ('Rohit Sharma', 1100)],
    'KKR': [('Sunil Narine', 1800), ('Rinku Singh', 1400), ('Varun Chakravarthy', 1100)],
    'SRH': [('Pat Cummins', 1800), ('Heinrich Klaasen', 1400), ('Abhishek Sharma', 1100)],
    'RR': [('Yashasvi Jaiswal', 1800), ('Vaibhav Suryavanshi', 1400), ('Ravindra Jadeja', 1100)],
    'DC': [('Axar Patel', 1800), ('KL Rahul', 1400), ('Rishabh Pant', 1100)],
    'LSG': [('Nicholas Pooran', 1800), ('Aiden Markram', 1400), ('Prince Yadav', 1100)],
    'GT': [('Shubman Gill', 1800), ('Rashid Khan', 1400), ('Mohammed Siraj', 1100)],
  };

  static AuctionModePreset modeById(String id) {
    return modes.firstWhere((m) => m.id == id, orElse: () => modes.first);
  }

  static List<AuctionTeam> buildTeams({int purse = 12000}) {
    final specs = [
      ('csk', 'CSK', 'Chennai Super Kings', '#F9CD05', '#111827', 'BALANCED'),
      ('mi', 'MI', 'Mumbai Indians', '#004BA0', '#FFFFFF', 'AGGRESSIVE'),
      ('rcb', 'RCB', 'Royal Challengers Bengaluru', '#EC1C24', '#FFFFFF', 'AGGRESSIVE'),
      ('kkr', 'KKR', 'Kolkata Knight Riders', '#3A225D', '#F5B700', 'SNIPER'),
      ('srh', 'SRH', 'Sunrisers Hyderabad', '#F26522', '#FFFFFF', 'AGGRESSIVE'),
      ('rr', 'RR', 'Rajasthan Royals', '#EA1A85', '#FFFFFF', 'VALUE_HUNTER'),
      ('dc', 'DC', 'Delhi Capitals', '#17479E', '#FFFFFF', 'BALANCED'),
      ('pbks', 'PBKS', 'Punjab Kings', '#ED1B24', '#FDE68A', 'SNIPER'),
      ('lsg', 'LSG', 'Lucknow Super Giants', '#00A8E8', '#FFFFFF', 'VALUE_HUNTER'),
      ('gt', 'GT', 'Gujarat Titans', '#1B2133', '#F5B700', 'BALANCED'),
    ];
    return specs
        .map(
          (s) => AuctionTeam(
            id: s.$1,
            code: s.$2,
            name: s.$3,
            color: s.$4,
            textColor: s.$5,
            botStyle: s.$6,
            isBot: true,
            purse: purse,
            players: [],
          ),
        )
        .toList();
  }

  static List<AuctionPlayer> buildPlayers() {
    final specs = [
      ('Virat Kohli', 'BAT', 'India', false, 200, 'Marquee', 90, {'m': 400, 'r': 13299, 'sr': 135.1}, ['Anchor', 'Chase Master', 'Captain']),
      ('Jasprit Bumrah', 'BOWL', 'India', false, 200, 'Marquee', 96, {'m': 261, 'w': 320, 'econ': 7.04}, ['Death Specialist', 'Powerplay Bowler', 'Captain']),
      ('Rohit Sharma', 'BAT', 'India', false, 200, 'Marquee', 86, {'m': 434, 'r': 11356, 'sr': 135.4}, ['Powerplay Opener', 'Captain']),
      ('Hardik Pandya', 'AR', 'India', false, 200, 'Marquee', 88, {'m': 309, 'r': 5563, 'sr': 144.6, 'w': 210, 'econ': 8.67}, ['Finisher', 'Power Hitter', 'Captain']),
      ('Rashid Khan', 'BOWL', 'Afghanistan', true, 200, 'Marquee', 97, {'m': 380, 'w': 473, 'econ': 6.83}, ['Spinner', 'Death Specialist', 'Captain']),
      ('Pat Cummins', 'BOWL', 'Australia', true, 200, 'Marquee', 83, {'m': 156, 'w': 170, 'econ': 8.41}, ['Captain', 'Powerplay Bowler']),
      ('Jos Buttler', 'WK', 'England', true, 200, 'Marquee', 92, {'m': 418, 'r': 12598, 'sr': 148.1}, ['Powerplay Opener', 'Power Hitter', 'Captain']),
      ('Rishabh Pant', 'WK', 'India', false, 200, 'Marquee', 86, {'m': 219, 'r': 5450, 'sr': 143.5}, ['Power Hitter', 'Finisher', 'Captain']),
      ('Suryakumar Yadav', 'BAT', 'India', false, 200, 'Marquee', 91, {'m': 341, 'r': 9190, 'sr': 155.5}, ['360° Striker', 'Middle-Overs Accelerator', 'Captain']),

      // Batters Set
      ('Shubman Gill', 'BAT', 'India', false, 150, 'Batters', 89, {'m': 187, 'r': 6079, 'sr': 141.2}, ['Powerplay Opener', 'Anchor', 'Captain']),
      ('Yashasvi Jaiswal', 'BAT', 'India', false, 150, 'Batters', 88, {'m': 119, 'r': 3593, 'sr': 151.8}, ['Powerplay Opener', 'Aggressive', 'Captain']),
      ('Travis Head', 'BAT', 'Australia', true, 200, 'Batters', 87, {'m': 188, 'r': 4962, 'sr': 150.8}, ['Powerplay Opener', 'Power Hitter']),
      ('Shreyas Iyer', 'BAT', 'India', false, 150, 'Batters', 87, {'m': 259, 'r': 7320, 'sr': 140.3}, ['Captain', 'Anchor']),
      ('Ruturaj Gaikwad', 'BAT', 'India', false, 150, 'Batters', 87, {'m': 144, 'r': 4666, 'sr': 137.1}, ['Powerplay Opener', 'Captain']),
      ('David Miller', 'BAT', 'South Africa', true, 150, 'Batters', 84, {'m': 491, 'r': 10543, 'sr': 138.9}, ['Finisher', 'Power Hitter']),
      ('Rinku Singh', 'BAT', 'India', false, 100, 'Batters', 82, {'m': 154, 'r': 2912, 'sr': 151.9}, ['Finisher', 'Clutch']),
      ('Tilak Varma', 'BAT', 'India', false, 100, 'Batters', 86, {'m': 159, 'r': 4377, 'sr': 145.7}, ['Middle-Overs Accelerator']),
      ('Devon Conway', 'BAT', 'New Zealand', true, 150, 'Batters', 85, {'m': 200, 'r': 6306, 'sr': 132.6}, ['Powerplay Opener', 'Consistent']),
      ('Sai Sudharsan', 'BAT', 'India', false, 75, 'Batters', 88, {'m': 67, 'r': 2733, 'sr': 145.6}, ['Anchor', 'Consistent']),
      ('Abhishek Sharma', 'BAT', 'India', false, 100, 'Batters', 94, {'m': 203, 'r': 5538, 'sr': 175.3}, ['Powerplay Opener', 'Power Hitter']),

      // All-Rounders Set
      ('Ravindra Jadeja', 'AR', 'India', false, 200, 'All-Rounders', 87, {'m': 338, 'r': 4034, 'sr': 130.2, 'w': 231, 'econ': 7.59}, ['Spinner', 'Finisher']),
      ('Sunil Narine', 'AR', 'West Indies', true, 150, 'All-Rounders', 97, {'m': 580, 'r': 4919, 'sr': 148.4, 'w': 592, 'econ': 6.16}, ['Spinner', 'Powerplay Opener']),
      ('Axar Patel', 'AR', 'India', false, 150, 'All-Rounders', 89, {'m': 312, 'r': 3387, 'sr': 131.4, 'w': 270, 'econ': 7.48}, ['Spinner', 'Economy']),
      ('Cameron Green', 'AR', 'Australia', true, 150, 'All-Rounders', 82, {'m': 83, 'r': 1770, 'sr': 147.9, 'w': 37, 'econ': 9.4}, ['Power Hitter', 'Pace AR']),
      ('Marcus Stoinis', 'AR', 'Australia', true, 100, 'All-Rounders', 86, {'m': 384, 'r': 7711, 'sr': 138.5, 'w': 208, 'econ': 8.93}, ['Finisher', 'Power Hitter']),
      ('Shivam Dube', 'AR', 'India', false, 100, 'All-Rounders', 83, {'m': 215, 'r': 3995, 'sr': 146.1, 'w': 85, 'econ': 9.39}, ['Spin Basher', 'Finisher']),
      ('Nitish Kumar Reddy', 'AR', 'India', false, 75, 'All-Rounders', 78, {'m': 59, 'r': 1142, 'sr': 144.6, 'w': 23, 'econ': 10.38}, ['Emerging Star', 'Pace AR']),
      ('Sam Curran', 'AR', 'England', true, 150, 'All-Rounders', 87, {'m': 307, 'r': 5179, 'sr': 135.6, 'w': 273, 'econ': 8.9}, ['Death Specialist', 'Swing']),
      ('Washington Sundar', 'AR', 'India', false, 75, 'All-Rounders', 84, {'m': 170, 'r': 1750, 'sr': 127.9, 'w': 114, 'econ': 7.17}, ['Spinner', 'Powerplay Bowler']),
      ('Venkatesh Iyer', 'AR', 'India', false, 100, 'All-Rounders', 84, {'m': 113, 'r': 2711, 'sr': 141.3, 'w': 30, 'econ': 7.6}, ['Power Hitter', 'Big-Match']),

      // Wicketkeepers Set
      ('KL Rahul', 'WK', 'India', false, 200, 'Wicketkeepers', 91, {'m': 237, 'r': 8262, 'sr': 139.6}, ['Anchor', 'Powerplay Opener', 'Captain']),
      ('Sanju Samson', 'WK', 'India', false, 150, 'Wicketkeepers', 88, {'m': 309, 'r': 8055, 'sr': 144.4}, ['Power Hitter', 'Captain']),
      ('Heinrich Klaasen', 'WK', 'South Africa', true, 200, 'Wicketkeepers', 88, {'m': 241, 'r': 6099, 'sr': 153.7}, ['Finisher', 'Spin Basher']),
      ('Nicholas Pooran', 'WK', 'West Indies', true, 150, 'Wicketkeepers', 88, {'m': 486, 'r': 11961, 'sr': 147.7}, ['Finisher', 'Power Hitter', 'Captain']),
      ('Ishan Kishan', 'WK', 'India', false, 150, 'Wicketkeepers', 89, {'m': 226, 'r': 6417, 'sr': 145.6}, ['Powerplay Opener', 'Left-Hander', 'Captain']),
      ('Quinton de Kock', 'WK', 'South Africa', true, 150, 'Wicketkeepers', 89, {'m': 402, 'r': 11490, 'sr': 138.7}, ['Powerplay Opener', 'Keeper']),
      ('Phil Salt', 'WK', 'England', true, 100, 'Wicketkeepers', 89, {'m': 309, 'r': 7818, 'sr': 153.9}, ['Powerplay Opener', 'Aggressive']),
      ('Jitesh Sharma', 'WK', 'India', false, 75, 'Wicketkeepers', 82, {'m': 138, 'r': 2498, 'sr': 153.5}, ['Finisher', 'Fearless']),

      // Bowlers Set
      ('Mitchell Starc', 'BOWL', 'Australia', true, 200, 'Bowlers', 87, {'m': 138, 'w': 185, 'econ': 8.19}, ['Powerplay Bowler', 'Express Pace']),
      ('Trent Boult', 'BOWL', 'New Zealand', true, 150, 'Bowlers', 88, {'m': 283, 'w': 344, 'econ': 8.19}, ['Powerplay Bowler', 'Swing']),
      ('Mohammed Shami', 'BOWL', 'India', false, 150, 'Bowlers', 82, {'m': 167, 'w': 181, 'econ': 8.7}, ['Powerplay Bowler', 'Seam']),
      ('Arshdeep Singh', 'BOWL', 'India', false, 150, 'Bowlers', 84, {'m': 213, 'w': 271, 'econ': 8.82}, ['Death Specialist', 'Swing']),
      ('Kuldeep Yadav', 'BOWL', 'India', false, 150, 'Bowlers', 89, {'m': 186, 'w': 230, 'econ': 7.82}, ['Spinner', 'Wicket-Taker']),
      ('Yuzvendra Chahal', 'BOWL', 'India', false, 150, 'Bowlers', 90, {'m': 303, 'w': 361, 'econ': 8.01}, ['Spinner', 'Leg-Break']),
      ('Matheesha Pathirana', 'BOWL', 'Sri Lanka', true, 200, 'Marquee', 83, {'m': 94, 'w': 126, 'econ': 8.68}, ['Death Specialist', 'Slinger']),
      ('Mohammed Siraj', 'BOWL', 'India', false, 100, 'Bowlers', 84, {'m': 167, 'w': 185, 'econ': 8.5}, ['Powerplay Bowler', 'Express Pace']),
      ('Kagiso Rabada', 'BOWL', 'South Africa', true, 150, 'Bowlers', 87, {'m': 239, 'w': 298, 'econ': 8.35}, ['Death Specialist', 'Express Pace']),
      ('Varun Chakravarthy', 'BOWL', 'India', false, 100, 'Bowlers', 90, {'m': 150, 'w': 196, 'econ': 7.71}, ['Spinner', 'Mystery']),
      ('Bhuvneshwar Kumar', 'BOWL', 'India', false, 100, 'Bowlers', 91, {'m': 313, 'w': 337, 'econ': 7.56}, ['Powerplay Bowler', 'Swing']),
      ('T Natarajan', 'BOWL', 'India', false, 75, 'Bowlers', 79, {'m': 95, 'w': 96, 'econ': 8.87}, ['Death Specialist', 'Yorkers']),
      ('Ravi Bishnoi', 'BOWL', 'India', false, 75, 'Bowlers', 88, {'m': 158, 'w': 184, 'econ': 7.76}, ['Spinner', 'Googly']),
      ('Harshit Rana', 'BOWL', 'India', false, 50, 'Bowlers', 76, {'m': 53, 'w': 62, 'econ': 9.68}, ['Death Specialist', 'Hit-The-Deck']),
      ('Mayank Yadav', 'BOWL', 'India', false, 50, 'Bowlers', 78, {'m': 32, 'w': 42, 'econ': 8.75}, ['Express Pace', 'Emerging Star']),
      ('Josh Hazlewood', 'BOWL', 'Australia', true, 150, 'Bowlers', 88, {'m': 128, 'w': 174, 'econ': 7.9}, ['Powerplay Bowler', 'Line & Length']),
      ('Noor Ahmad', 'BOWL', 'Afghanistan', true, 75, 'Bowlers', 90, {'m': 164, 'w': 199, 'econ': 7.49}, ['Spinner', 'Wrist-Spin']),
      ('Avesh Khan', 'BOWL', 'India', false, 75, 'Bowlers', 82, {'m': 141, 'w': 166, 'econ': 8.86}, ['Death Specialist', 'Hard Length']),

      // Expanded Batters Pool (+40)
      ('Rajat Patidar', 'BAT', 'India', false, 100, 'Batters', 89, {'m': 98, 'r': 3015, 'sr': 160.8}, ['Spin Basher', 'Captain']),
      ('Riyan Parag', 'BAT', 'India', false, 100, 'Batters', 82, {'m': 134, 'r': 2855, 'sr': 144.1}, ['Finisher', 'Accelerator', 'Captain']),
      ('Shimron Hetmyer', 'BAT', 'West Indies', true, 100, 'Batters', 85, {'m': 359, 'r': 7476, 'sr': 147.9}, ['Finisher', 'Power Hitter']),
      ('Nitish Rana', 'BAT', 'India', false, 100, 'Batters', 84, {'m': 188, 'r': 4639, 'sr': 139.4}, ['Left-Hander', 'Accelerator']),
      ('Rahul Tripathi', 'BAT', 'India', false, 75, 'Batters', 81, {'m': 138, 'r': 3148, 'sr': 135.1}, ['Aggressive', 'Anchor']),
      ('Aiden Markram', 'BAT', 'South Africa', true, 150, 'Batters', 84, {'m': 206, 'r': 5320, 'sr': 139.2}, ['Captain', 'Anchor']),
      ('Tim David', 'BAT', 'Australia', true, 100, 'Batters', 87, {'m': 333, 'r': 6640, 'sr': 162.3}, ['Finisher', 'Power Hitter']),
      ('Jake Fraser-McGurk', 'BAT', 'Australia', true, 100, 'Batters', 81, {'m': 105, 'r': 2110, 'sr': 155.6}, ['Powerplay Opener', 'Power Hitter']),
      ('Will Jacks', 'BAT', 'England', true, 100, 'Batters', 87, {'m': 228, 'r': 5601, 'sr': 155.8}, ['Powerplay Opener', 'Power Hitter']),
      ('Rovman Powell', 'BAT', 'West Indies', true, 100, 'Batters', 81, {'m': 378, 'r': 7092, 'sr': 142.1}, ['Finisher', 'Power Hitter', 'Captain']),
      ('Dewald Brevis', 'BAT', 'South Africa', true, 75, 'Batters', 85, {'m': 151, 'r': 3747, 'sr': 153.4}, ['Emerging Star', 'Power Hitter']),
      ('Harry Brook', 'BAT', 'England', true, 150, 'Batters', 84, {'m': 151, 'r': 3685, 'sr': 155.5}, ['Accelerator', 'Middle-Order', 'Captain']),
      ('Rachin Ravindra', 'BAT', 'New Zealand', true, 100, 'Batters', 77, {'m': 132, 'r': 2216, 'sr': 139.4}, ['Powerplay Opener', 'Left-Hander']),
      ('Daryl Mitchell', 'BAT', 'New Zealand', true, 100, 'Batters', 82, {'m': 218, 'r': 5111, 'sr': 140.6}, ['Anchor', 'Consistent']),
      ('Steve Smith', 'BAT', 'Australia', true, 150, 'Batters', 84, {'m': 250, 'r': 6376, 'sr': 135.2}, ['Anchor', 'Captain']),
      ('Glenn Phillips', 'BAT', 'New Zealand', true, 100, 'Batters', 84, {'m': 268, 'r': 7024, 'sr': 141.8}, ['Power Hitter', 'Finisher']),
      ('Finn Allen', 'BAT', 'New Zealand', true, 75, 'Batters', 94, {'m': 208, 'r': 6230, 'sr': 177.7}, ['Powerplay Opener', 'Aggressive']),
      ('Rilee Rossouw', 'BAT', 'South Africa', true, 75, 'Batters', 86, {'m': 363, 'r': 9026, 'sr': 146.9}, ['Power Hitter', 'Left-Hander']),
      ('Prithvi Shaw', 'BAT', 'India', false, 75, 'Batters', 84, {'m': 112, 'r': 2746, 'sr': 150.5}, ['Powerplay Opener', 'Aggressive']),
      ('Mayank Agarwal', 'BAT', 'India', false, 75, 'Batters', 80, {'m': 165, 'r': 3560, 'sr': 132.1}, ['Powerplay Opener', 'Experienced', 'Captain']),
      ('Devdutt Padikkal', 'BAT', 'India', false, 75, 'Batters', 82, {'m': 116, 'r': 3088, 'sr': 134.5}, ['Left-Hander', 'Anchor']),
      ('Manish Pandey', 'BAT', 'India', false, 50, 'Batters', 80, {'m': 263, 'r': 5790, 'sr': 124.5}, ['Anchor', 'Experienced']),
      ('Karun Nair', 'BAT', 'India', false, 50, 'Batters', 81, {'m': 142, 'r': 3100, 'sr': 137.0}, ['Anchor', 'Consistent']),
      ('Deepak Hooda', 'BAT', 'India', false, 50, 'Batters', 77, {'m': 190, 'r': 2768, 'sr': 132.4}, ['Power Hitter', 'Middle-Order']),
      ('Shahrukh Khan', 'BAT', 'India', false, 75, 'Batters', 77, {'m': 102, 'r': 1272, 'sr': 145.9}, ['Finisher', 'Power Hitter']),
      ('Ashutosh Sharma', 'BAT', 'India', false, 50, 'Batters', 81, {'m': 46, 'r': 945, 'sr': 173.1}, ['Finisher', 'Emerging Star']),
      ('Shashank Singh', 'BAT', 'India', false, 75, 'Batters', 78, {'m': 87, 'r': 1322, 'sr': 147.2}, ['Finisher', 'Clutch']),
      ('Nehal Wadhera', 'BAT', 'India', false, 50, 'Batters', 78, {'m': 56, 'r': 994, 'sr': 142.6}, ['Emerging Star', 'Left-Hander']),
      ('Angkrish Raghuvanshi', 'BAT', 'India', false, 50, 'Batters', 81, {'m': 47, 'r': 1267, 'sr': 145.0}, ['Emerging Star', 'Powerplay Opener']),
      ('Ayush Badoni', 'BAT', 'India', false, 50, 'Batters', 79, {'m': 85, 'r': 1588, 'sr': 139.2}, ['Finisher', '360° Striker']),
      ('Sameer Rizvi', 'BAT', 'India', false, 50, 'Batters', 80, {'m': 39, 'r': 955, 'sr': 152.1}, ['Emerging Star', 'Power Hitter']),
      ('Abhinav Manohar', 'BAT', 'India', false, 50, 'Batters', 75, {'m': 38, 'r': 602, 'sr': 132.6}, ['Finisher', 'Power Hitter']),
      ('Abdul Samad', 'BAT', 'India', false, 50, 'Batters', 80, {'m': 96, 'r': 1591, 'sr': 151.4}, ['Finisher', 'Power Hitter']),
      ('Sarfaraz Khan', 'BAT', 'India', false, 50, 'Batters', 76, {'m': 92, 'r': 1195, 'sr': 140.9}, ['Accelerator', 'Spin Basher']),
      ('Yash Dhull', 'BAT', 'India', false, 50, 'Batters', 77, {'m': 24, 'r': 747, 'sr': 137.8}, ['Emerging Star', 'Anchor']),
      ('Priyam Garg', 'BAT', 'India', false, 50, 'Batters', 73, {'m': 43, 'r': 613, 'sr': 119.7}, ['Anchor', 'Youngster']),
      ('Anmolpreet Singh', 'BAT', 'India', false, 50, 'Batters', 78, {'m': 59, 'r': 1333, 'sr': 140.5}, ['Powerplay Opener', 'Youngster']),

      // Expanded Wicketkeepers Pool (+16)
      ('Dhruv Jurel', 'WK', 'India', false, 100, 'Wicketkeepers', 80, {'m': 68, 'r': 1276, 'sr': 148.2}, ['Finisher', 'Keeper']),
      ('Tristan Stubbs', 'WK', 'South Africa', true, 100, 'Wicketkeepers', 82, {'m': 175, 'r': 3631, 'sr': 141.4}, ['Finisher', 'Power Hitter']),
      ('Rahmanullah Gurbaz', 'WK', 'Afghanistan', true, 100, 'Wicketkeepers', 82, {'m': 150, 'r': 3380, 'sr': 146.1}, ['Powerplay Opener', 'Aggressive']),
      ('Prabhsimran Singh', 'WK', 'India', false, 75, 'Wicketkeepers', 87, {'m': 106, 'r': 3006, 'sr': 152.6}, ['Powerplay Opener', 'Power Hitter']),
      ('Abhishek Porel', 'WK', 'India', false, 50, 'Wicketkeepers', 80, {'m': 46, 'r': 1074, 'sr': 148.3}, ['Powerplay Opener', 'Left-Hander']),
      ('Jonny Bairstow', 'WK', 'England', true, 150, 'Wicketkeepers', 86, {'m': 216, 'r': 5729, 'sr': 142.4}, ['Powerplay Opener', 'Power Hitter', 'Captain']),
      ('Josh Inglis', 'WK', 'Australia', true, 100, 'Wicketkeepers', 85, {'m': 172, 'r': 4152, 'sr': 152.0}, ['Powerplay Opener', 'Keeper']),
      ('Ryan Rickelton', 'WK', 'South Africa', true, 75, 'Wicketkeepers', 88, {'m': 125, 'r': 3687, 'sr': 154.1}, ['Powerplay Opener', 'Left-Hander']),
      ('Shai Hope', 'WK', 'West Indies', true, 75, 'Wicketkeepers', 82, {'m': 230, 'r': 6265, 'sr': 131.9}, ['Anchor', 'Keeper', 'Captain']),
      ('Anuj Rawat', 'WK', 'India', false, 50, 'Wicketkeepers', 75, {'m': 57, 'r': 938, 'sr': 123.4}, ['Keeper', 'Left-Hander']),
      ('KS Bharat', 'WK', 'India', false, 50, 'Wicketkeepers', 72, {'m': 47, 'r': 725, 'sr': 111.5}, ['Anchor', 'Keeper']),
      ('Vishnu Vinod', 'WK', 'India', false, 50, 'Wicketkeepers', 77, {'m': 47, 'r': 977, 'sr': 141.0}, ['Power Hitter', 'Keeper']),
      ('Kumar Kushagra', 'WK', 'India', false, 50, 'Wicketkeepers', 72, {'m': 6, 'r': 21, 'sr': 95.5}, ['Emerging Star', 'Keeper']),

      // Expanded All-Rounders Pool (+32)
      ('Krunal Pandya', 'AR', 'India', false, 100, 'All-Rounders', 87, {'m': 217, 'r': 2838, 'sr': 130.5, 'w': 158, 'econ': 7.47}, ['Spinner', 'Economy']),
      ('Shardul Thakur', 'AR', 'India', false, 100, 'All-Rounders', 81, {'m': 178, 'r': 503, 'sr': 129.3, 'w': 201, 'econ': 9.28}, ['Pace AR', 'Wicket-Taker']),
      ('Rahul Tewatia', 'AR', 'India', false, 75, 'All-Rounders', 82, {'m': 166, 'r': 1989, 'sr': 143.8, 'w': 56, 'econ': 7.65}, ['Finisher', 'Spinner']),
      ('Wanindu Hasaranga', 'AR', 'Sri Lanka', true, 150, 'All-Rounders', 94, {'m': 228, 'r': 2158, 'sr': 141.8, 'w': 334, 'econ': 7.22}, ['Spinner', 'Googly']),
      ('Azmatullah Omarzai', 'AR', 'Afghanistan', true, 75, 'All-Rounders', 83, {'m': 86, 'r': 1149, 'sr': 144.3, 'w': 88, 'econ': 9.04}, ['Pace AR', 'Swing']),
      ('Romario Shepherd', 'AR', 'West Indies', true, 75, 'All-Rounders', 84, {'m': 275, 'r': 2816, 'sr': 152.3, 'w': 235, 'econ': 9.4}, ['Finisher', 'Power Hitter']),
      ('Mitchell Santner', 'AR', 'New Zealand', true, 100, 'All-Rounders', 89, {'m': 253, 'r': 2669, 'sr': 132.1, 'w': 265, 'econ': 7.2}, ['Spinner', 'Economy', 'Captain']),
      ('Jason Holder', 'AR', 'West Indies', true, 100, 'All-Rounders', 89, {'m': 357, 'r': 3670, 'sr': 139.0, 'w': 405, 'econ': 8.42}, ['Pace AR', 'Bounce', 'Captain']),
      ('Sikandar Raza', 'AR', 'Zimbabwe', true, 75, 'All-Rounders', 89, {'m': 319, 'r': 6174, 'sr': 136.1, 'w': 234, 'econ': 7.42}, ['Spinner', 'Finisher']),
      ('Ben Stokes', 'AR', 'England', true, 200, 'All-Rounders', 83, {'m': 121, 'r': 2446, 'sr': 135.0, 'w': 76, 'econ': 8.7}, ['Big-Match', 'Captain']),
      ('Shakib Al Hasan', 'AR', 'Bangladesh', true, 100, 'All-Rounders', 94, {'m': 389, 'r': 6507, 'sr': 126.2, 'w': 420, 'econ': 6.92}, ['Spinner', 'Experienced', 'Captain']),
      ('Kyle Mayers', 'AR', 'West Indies', true, 75, 'All-Rounders', 81, {'m': 212, 'r': 4199, 'sr': 133.3, 'w': 69, 'econ': 8.15}, ['Powerplay Opener', 'Power Hitter']),
      ('Chris Woakes', 'AR', 'England', true, 100, 'All-Rounders', 81, {'m': 120, 'r': 673, 'sr': 123.9, 'w': 127, 'econ': 8.37}, ['Powerplay Bowler', 'Swing']),
      ('Daniel Sams', 'AR', 'Australia', true, 75, 'All-Rounders', 88, {'m': 237, 'r': 2458, 'sr': 151.0, 'w': 291, 'econ': 8.81}, ['Pace AR', 'Death Specialist']),
      ('Dwayne Pretorius', 'AR', 'South Africa', true, 50, 'All-Rounders', 81, {'m': 220, 'r': 2033, 'sr': 134.8, 'w': 195, 'econ': 8.62}, ['Death Specialist', 'Pace AR']),
      ('Harpreet Brar', 'AR', 'India', false, 50, 'All-Rounders', 81, {'m': 91, 'r': 382, 'sr': 115.4, 'w': 83, 'econ': 7.54}, ['Spinner', 'Economy']),
      ('Shahbaz Ahmed', 'AR', 'India', false, 75, 'All-Rounders', 79, {'m': 94, 'r': 953, 'sr': 125.2, 'w': 55, 'econ': 8.25}, ['Spinner', 'Finisher']),
      ('Mahipal Lomror', 'AR', 'India', false, 50, 'All-Rounders', 79, {'m': 81, 'r': 1661, 'sr': 133.8, 'w': 5, 'econ': 7.45}, ['Power Hitter', 'Left-Hander']),
      ('Ramandeep Singh', 'AR', 'India', false, 75, 'All-Rounders', 76, {'m': 74, 'r': 729, 'sr': 153.2, 'w': 19, 'econ': 9.87}, ['Finisher', 'Power Hitter']),
      ('Naman Dhir', 'AR', 'India', false, 50, 'All-Rounders', 81, {'m': 60, 'r': 1160, 'sr': 176.0, 'w': 8, 'econ': 9.52}, ['Emerging Star', 'Power Hitter']),
      ('Vijay Shankar', 'AR', 'India', false, 50, 'All-Rounders', 79, {'m': 127, 'r': 2109, 'sr': 130.8, 'w': 21, 'econ': 8.33}, ['Middle-Order', 'Pace AR']),
      ('Swapnil Singh', 'AR', 'India', false, 50, 'All-Rounders', 80, {'m': 51, 'r': 585, 'sr': 122.6, 'w': 39, 'econ': 7.24}, ['Spinner', 'Utility']),
      ('Lalit Yadav', 'AR', 'India', false, 50, 'All-Rounders', 81, {'m': 73, 'r': 1055, 'sr': 133.5, 'w': 39, 'econ': 7.61}, ['Utility', 'Off-Spinner']),
      ('Rishi Dhawan', 'AR', 'India', false, 50, 'All-Rounders', 81, {'m': 69, 'r': 624, 'sr': 123.8, 'w': 60, 'econ': 7.87}, ['Swing', 'Pace AR']),
      ('Rajvardhan Hangargekar', 'AR', 'India', false, 50, 'All-Rounders', 72, {'m': 4, 'r': 6, 'sr': 85.7, 'w': 3, 'econ': 9.38}, ['Express Pace', 'Emerging Star']),
      ('Krishnappa Gowtham', 'AR', 'India', false, 50, 'All-Rounders', 81, {'m': 62, 'r': 476, 'sr': 154.0, 'w': 47, 'econ': 7.67}, ['Off-Spinner', 'Power Hitter']),
      ('Arshad Khan', 'AR', 'India', false, 50, 'All-Rounders', 73, {'m': 29, 'r': 163, 'sr': 135.8, 'w': 18, 'econ': 10.97}, ['Powerplay Bowler', 'Swing']),

      // Expanded Bowlers Pool (+52)
      ('Deepak Chahar', 'BOWL', 'India', false, 100, 'Bowlers', 86, {'m': 155, 'w': 173, 'econ': 7.96}, ['Powerplay Bowler', 'Swing']),
      ('Prasidh Krishna', 'BOWL', 'India', false, 100, 'Bowlers', 80, {'m': 107, 'w': 118, 'econ': 8.86}, ['Hit-The-Deck', 'Express Pace']),
      ('Khaleel Ahmed', 'BOWL', 'India', false, 75, 'Bowlers', 83, {'m': 118, 'w': 141, 'econ': 8.58}, ['Powerplay Bowler', 'Swing']),
      ('Mukesh Kumar', 'BOWL', 'India', false, 75, 'Bowlers', 77, {'m': 80, 'w': 92, 'econ': 9.34}, ['Death Specialist', 'Yorkers']),
      ('Ishant Sharma', 'BOWL', 'India', false, 75, 'Bowlers', 81, {'m': 155, 'w': 125, 'econ': 8.27}, ['Powerplay Bowler', 'Experienced']),
      ('Umesh Yadav', 'BOWL', 'India', false, 75, 'Bowlers', 82, {'m': 176, 'w': 170, 'econ': 8.5}, ['Powerplay Bowler', 'Express Pace']),
      ('Lockie Ferguson', 'BOWL', 'New Zealand', true, 150, 'Bowlers', 89, {'m': 186, 'w': 234, 'econ': 7.89}, ['Express Pace', 'Middle-Overs']),
      ('Anrich Nortje', 'BOWL', 'South Africa', true, 150, 'Bowlers', 87, {'m': 143, 'w': 174, 'econ': 7.94}, ['Express Pace', 'Death Specialist']),
      ('Gerald Coetzee', 'BOWL', 'South Africa', true, 100, 'Bowlers', 81, {'m': 77, 'w': 104, 'econ': 8.85}, ['Express Pace', 'Aggressive']),
      ('Jofra Archer', 'BOWL', 'England', true, 200, 'Bowlers', 88, {'m': 200, 'w': 257, 'econ': 8.1}, ['Express Pace', 'Death Specialist']),
      ('Mark Wood', 'BOWL', 'England', true, 150, 'Bowlers', 83, {'m': 54, 'w': 80, 'econ': 8.1}, ['Express Pace', 'Wicket-Taker']),
      ('Lungi Ngidi', 'BOWL', 'South Africa', true, 100, 'Bowlers', 84, {'m': 154, 'w': 197, 'econ': 8.43}, ['Powerplay Bowler', 'Slower Balls']),
      ('Alzarri Joseph', 'BOWL', 'West Indies', true, 100, 'Bowlers', 82, {'m': 196, 'w': 245, 'econ': 8.83}, ['Express Pace', 'Bounce']),
      ('Reece Topley', 'BOWL', 'England', true, 75, 'Bowlers', 81, {'m': 162, 'w': 190, 'econ': 8.51}, ['Powerplay Bowler', 'Swing']),
      ('Maheesh Theekshana', 'BOWL', 'Sri Lanka', true, 100, 'Bowlers', 88, {'m': 214, 'w': 218, 'econ': 7.41}, ['Spinner', 'Powerplay Bowler']),
      ('Adam Zampa', 'BOWL', 'Australia', true, 100, 'Bowlers', 91, {'m': 329, 'w': 396, 'econ': 7.53}, ['Spinner', 'Leg-Break']),
      ('Adil Rashid', 'BOWL', 'England', true, 100, 'Bowlers', 88, {'m': 266, 'w': 306, 'econ': 7.42}, ['Spinner', 'Googly']),
      ('Mujeeb Ur Rahman', 'BOWL', 'Afghanistan', true, 75, 'Bowlers', 91, {'m': 218, 'w': 222, 'econ': 6.94}, ['Spinner', 'Powerplay Bowler']),
      ('Fazalhaq Farooqi', 'BOWL', 'Afghanistan', true, 75, 'Bowlers', 84, {'m': 94, 'w': 120, 'econ': 8.11}, ['Powerplay Bowler', 'Swing']),
      ('Naveen-ul-Haq', 'BOWL', 'Afghanistan', true, 75, 'Bowlers', 82, {'m': 156, 'w': 190, 'econ': 8.66}, ['Death Specialist', 'Slower Balls']),
      ('Nuwan Thushara', 'BOWL', 'Sri Lanka', true, 75, 'Bowlers', 80, {'m': 99, 'w': 120, 'econ': 8.62}, ['Slinger', 'Death Specialist']),
      ('Mustafizur Rahman', 'BOWL', 'Bangladesh', true, 100, 'Bowlers', 93, {'m': 303, 'w': 385, 'econ': 7.54}, ['Death Specialist', 'Cutters']),
      ('Sandeep Sharma', 'BOWL', 'India', false, 100, 'Bowlers', 86, {'m': 174, 'w': 180, 'econ': 8.03}, ['Powerplay Bowler', 'Death Specialist']),
      ('Jaydev Unadkat', 'BOWL', 'India', false, 50, 'Bowlers', 86, {'m': 174, 'w': 203, 'econ': 8.21}, ['Slower Balls', 'Experienced']),
      ('Umran Malik', 'BOWL', 'India', false, 50, 'Bowlers', 78, {'m': 42, 'w': 54, 'econ': 9.1}, ['Express Pace', 'Emerging Star']),
      ('Mohsin Khan', 'BOWL', 'India', false, 75, 'Bowlers', 85, {'m': 62, 'w': 79, 'econ': 7.74}, ['Powerplay Bowler', 'Swing']),
      ('Yash Dayal', 'BOWL', 'India', false, 75, 'Bowlers', 77, {'m': 67, 'w': 64, 'econ': 8.94}, ['Death Specialist', 'Swing']),
      ('Yash Thakur', 'BOWL', 'India', false, 50, 'Bowlers', 82, {'m': 60, 'w': 80, 'econ': 8.44}, ['Death Specialist', 'Yorkers']),
      ('Akash Deep', 'BOWL', 'India', false, 75, 'Bowlers', 77, {'m': 35, 'w': 35, 'econ': 8.57}, ['Express Pace', 'Seam']),
      ('Akash Madhwal', 'BOWL', 'India', false, 50, 'Bowlers', 77, {'m': 37, 'w': 44, 'econ': 9.0}, ['Death Specialist', 'Yorkers']),
      ('Vaibhav Arora', 'BOWL', 'India', false, 50, 'Bowlers', 78, {'m': 58, 'w': 66, 'econ': 8.97}, ['Powerplay Bowler', 'Swing']),
      ('Suyash Sharma', 'BOWL', 'India', false, 50, 'Bowlers', 80, {'m': 55, 'w': 56, 'econ': 8.25}, ['Spinner', 'Mystery']),
      ('Mayank Markande', 'BOWL', 'India', false, 50, 'Bowlers', 80, {'m': 76, 'w': 72, 'econ': 8.3}, ['Spinner', 'Leg-Break']),
      ('Rahul Chahar', 'BOWL', 'India', false, 75, 'Bowlers', 86, {'m': 112, 'w': 119, 'econ': 7.61}, ['Spinner', 'Leg-Break']),
      ('Karn Sharma', 'BOWL', 'India', false, 50, 'Bowlers', 83, {'m': 130, 'w': 117, 'econ': 7.95}, ['Spinner', 'Leg-Break']),
      ('Sai Kishore', 'BOWL', 'India', false, 75, 'Bowlers', 89, {'m': 76, 'w': 91, 'econ': 6.76}, ['Spinner', 'Economy']),
      ('Chetan Sakariya', 'BOWL', 'India', false, 50, 'Bowlers', 84, {'m': 52, 'w': 72, 'econ': 7.81}, ['Powerplay Bowler', 'Swing']),
      ('Tushar Deshpande', 'BOWL', 'India', false, 75, 'Bowlers', 79, {'m': 94, 'w': 119, 'econ': 9.33}, ['Powerplay Bowler', 'Wicket-Taker']),
      ('Simarjeet Singh', 'BOWL', 'India', false, 50, 'Bowlers', 77, {'m': 36, 'w': 36, 'econ': 8.68}, ['Express Pace', 'Hit-The-Deck']),
      ('Rasikh Salam', 'BOWL', 'India', false, 50, 'Bowlers', 78, {'m': 44, 'w': 51, 'econ': 8.87}, ['Death Specialist', 'Slower Balls']),
      ('Vyshak Vijaykumar', 'BOWL', 'India', false, 50, 'Bowlers', 73, {'m': 40, 'w': 41, 'econ': 9.87}, ['Death Specialist', 'Knuckleball']),
      ('Vidwath Kaverappa', 'BOWL', 'India', false, 50, 'Bowlers', 75, {'m': 7, 'w': 12, 'econ': 7.45}, ['Powerplay Bowler', 'Swing']),
      ('Shivam Mavi', 'BOWL', 'India', false, 50, 'Bowlers', 78, {'m': 48, 'w': 48, 'econ': 8.75}, ['Express Pace', 'Outswing']),
      ('Navdeep Saini', 'BOWL', 'India', false, 50, 'Bowlers', 80, {'m': 71, 'w': 55, 'econ': 7.85}, ['Express Pace', 'Bounce']),
      ('Kuldip Sen', 'BOWL', 'India', false, 50, 'Bowlers', 75, {'m': 33, 'w': 29, 'econ': 8.91}, ['Express Pace', 'Emerging Star']),
      ('Kartik Tyagi', 'BOWL', 'India', false, 50, 'Bowlers', 73, {'m': 42, 'w': 37, 'econ': 9.65}, ['Death Specialist', 'Yorkers']),
      ('Nathan Ellis', 'BOWL', 'Australia', true, 75, 'Bowlers', 87, {'m': 166, 'w': 216, 'econ': 8.02}, ['Death Specialist', 'Slower Balls']),
      ('Spencer Johnson', 'BOWL', 'Australia', true, 75, 'Bowlers', 83, {'m': 75, 'w': 98, 'econ': 8.1}, ['Express Pace', 'Swing']),
      ('Riley Meredith', 'BOWL', 'Australia', true, 75, 'Bowlers', 84, {'m': 161, 'w': 218, 'econ': 8.57}, ['Express Pace', 'Bounce']),
      ('Jhye Richardson', 'BOWL', 'Australia', true, 100, 'Bowlers', 84, {'m': 107, 'w': 140, 'econ': 8.11}, ['Powerplay Bowler', 'Swing']),
      ('Dilshan Madushanka', 'BOWL', 'Sri Lanka', true, 75, 'Bowlers', 72, {'m': 56, 'w': 53, 'econ': 9.35}, ['Powerplay Bowler', 'Swing']),

      // IPL 2027 Registered & Top Breakout Stars (+20)
      ('Vaibhav Suryavanshi', 'BAT', 'India', false, 100, 'Batters', 92, {'m': 37, 'r': 1456, 'sr': 218.9}, ['Powerplay Opener', 'Power Hitter', 'Orange Cap']),
      ('Priyansh Arya', 'BAT', 'India', false, 100, 'Batters', 89, {'m': 49, 'r': 1654, 'sr': 185.0}, ['Powerplay Opener', 'Left-Hander']),
      ('Pathum Nissanka', 'BAT', 'Sri Lanka', true, 75, 'Batters', 81, {'m': 140, 'r': 3973, 'sr': 132.3}, ['Powerplay Opener', 'Consistent']),
      ('Bevon Jacobs', 'BAT', 'New Zealand', true, 200, 'Batters', 77, {'m': 58, 'r': 1392, 'sr': 148.1}, ['Finisher', 'Power Hitter']),
      ('Uday Saharan', 'BAT', 'India', false, 50, 'Batters', 73, {'m': 10, 'r': 231, 'sr': 171.1}, ['Anchor', 'Emerging Star']),
      ('Siddharth Joon', 'WK', 'India', false, 50, 'Wicketkeepers', 86, {'m': 14, 'r': 420, 'sr': 168.0}, ['Power Hitter', 'Keeper', 'Emerging Star']),
      ('Kusal Mendis', 'WK', 'Sri Lanka', true, 100, 'Wicketkeepers', 81, {'m': 186, 'r': 5050, 'sr': 137.2}, ['Powerplay Opener', 'Keeper']),
      ('Sam Billings', 'WK', 'England', true, 200, 'Wicketkeepers', 81, {'m': 371, 'r': 7571, 'sr': 135.9}, ['Finisher', 'Keeper']),
      ('Dan Lawrence', 'AR', 'England', true, 200, 'All-Rounders', 82, {'m': 165, 'r': 3675, 'sr': 142.3, 'w': 64, 'econ': 7.56}, ['Power Hitter', 'Off-Spinner']),
      ('Michael Bracewell', 'AR', 'New Zealand', true, 200, 'All-Rounders', 82, {'m': 164, 'r': 2795, 'sr': 141.8, 'w': 98, 'econ': 8.47}, ['Off-Spinner', 'Finisher']),
      ('Anshul Kamboj', 'AR', 'India', false, 75, 'All-Rounders', 77, {'m': 29, 'r': 83, 'sr': 129.7, 'w': 37, 'econ': 9.66}, ['Powerplay Bowler', 'Pace AR']),
      ('James Coles', 'AR', 'England', true, 75, 'All-Rounders', 79, {'m': 57, 'r': 1231, 'sr': 144.8, 'w': 41, 'econ': 8.6}, ['Emerging Star', 'Spinner']),
      ('Wiaan Mulder', 'AR', 'South Africa', true, 200, 'All-Rounders', 77, {'m': 128, 'r': 2102, 'sr': 131.5, 'w': 73, 'econ': 9.28}, ['Pace AR', 'Seam']),
      ('Tom Curran', 'AR', 'England', true, 200, 'All-Rounders', 84, {'m': 254, 'r': 2427, 'sr': 140.6, 'w': 255, 'econ': 8.76}, ['Death Specialist', 'Pace AR']),
      ('Sonny Baker', 'BOWL', 'England', true, 200, 'Bowlers', 79, {'m': 21, 'w': 38, 'econ': 8.03}, ['Express Pace', 'Death Specialist']),
      ('Nahid Rana', 'BOWL', 'Bangladesh', true, 200, 'Bowlers', 78, {'m': 35, 'w': 40, 'econ': 7.79}, ['Express Pace', 'Bounce']),
      ('Bailapudi Yeswanth', 'BOWL', 'India', false, 50, 'Bowlers', 77, {'m': 11, 'w': 12, 'econ': 6.36}, ['Spinner', 'Leg-Break', 'Emerging Star']),
      ('Will O\'Rourke', 'BOWL', 'New Zealand', true, 200, 'Bowlers', 78, {'m': 53, 'w': 60, 'econ': 8.36}, ['Express Pace', 'Bounce']),
      ('Allah Ghazanfar', 'BOWL', 'Afghanistan', true, 100, 'Bowlers', 81, {'m': 54, 'w': 58, 'econ': 7.98}, ['Spinner', 'Mystery']),
      ('Digvesh Singh Rathi', 'BOWL', 'India', false, 50, 'Bowlers', 78, {'m': 33, 'w': 36, 'econ': 8.56}, ['Spinner', 'Mystery', 'Emerging Star']),
      ('Prince Yadav', 'BOWL', 'India', false, 50, 'Bowlers', 74, {'m': 40, 'w': 39, 'econ': 9.34}, ['Express Pace', 'Emerging Star']),

      // Andhra Pradesh (ACA) IPL Players (+7)
      ('Ashwin Hebbar', 'BAT', 'India', false, 50, 'Batters', 76, {'m': 46, 'r': 1239, 'sr': 136.6}, ['Finisher', 'Power Hitter', 'Emerging Star']),
      ('Satyanarayana Raju', 'BOWL', 'India', false, 50, 'Bowlers', 77, {'m': 13, 'w': 24, 'econ': 8.3}, ['Death Specialist', 'Powerplay Bowler']),
      ('SDNV Prasad', 'WK', 'India', false, 50, 'Wicketkeepers', 72, {'m': 11, 'r': 231, 'sr': 148.1}, ['Finisher', 'Keeper', 'Left-Hander']),
      ('Shaik Rasheed', 'BAT', 'India', false, 50, 'Batters', 75, {'m': 18, 'r': 564, 'sr': 125.6}, ['Anchor', 'Emerging Star']),
      ('Tripurana Vijay', 'AR', 'India', false, 50, 'All-Rounders', 72, {'m': 6, 'r': 25, 'sr': 75.8, 'w': 7, 'econ': 9.62}, ['Spinner', 'Emerging Star']),
      ('Pyla Avinash', 'AR', 'India', false, 50, 'All-Rounders', 78, {'m': 12, 'r': 260, 'w': 7}, ['Power Hitter', 'Pace AR']),
      ('Ricky Bhui', 'BAT', 'India', false, 50, 'Batters', 78, {'m': 45, 'r': 1119, 'sr': 147.0}, ['Anchor']),
    ];
    int i = 0;
    return specs.map((p) {
      i += 1;
      return AuctionPlayer(
        id: 'lp-$i',
        name: p.$1,
        role: p.$2,
        country: p.$3,
        overseas: p.$4,
        basePrice: p.$5,
        set: p.$6,
        rating: p.$7,
        stats: Map<String, dynamic>.from(p.$8),
        traits: List<String>.from(p.$9),
      );
    }).toList();
  }
}
