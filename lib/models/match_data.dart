class MatchData {
  final String team1Name;
  final String team2Name;
  final int overs;

  MatchData({
    required this.team1Name,
    required this.team2Name,
    required this.overs,
  });

  int get totalClips => overs * 6;
}