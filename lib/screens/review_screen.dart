import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';
import '../services/api_service.dart';
import '../models/video_clip.dart';
import '../models/match_data.dart';

class ReviewScreen extends StatefulWidget {
  final MatchData matchData;

  const ReviewScreen({super.key, required this.matchData});

  @override
  State<ReviewScreen> createState() => _ReviewScreenState();
}

class _ReviewScreenState extends State<ReviewScreen> {
  List<VideoClip> _clips = [];
  bool _isLoading = true;
  VideoPlayerController? _controller;
  bool _isPlaying = false;
  double _playbackSpeed = 1.0;
  final ApiService _apiService = ApiService();
  final TransformationController _transformationController = TransformationController();
  double _zoomLevel = 1.0;

  @override
  void initState() {
    super.initState();
    _loadClips();
  }

  @override
  void dispose() {
    _controller?.dispose();
    _transformationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 360;

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Expanded(
              child: Text(
                '${widget.matchData.team1Name} vs ${widget.matchData.team2Name}',
                style: TextStyle(
                  fontSize: isSmallScreen ? 12 : 14,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        actions: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            margin: const EdgeInsets.only(right: 8),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${widget.matchData.overs} overs',
              style: TextStyle(
                fontSize: isSmallScreen ? 10 : 12,
                fontWeight: FontWeight.w600,
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _loadClips,
            tooltip: 'Refresh',
            iconSize: isSmallScreen ? 20 : 24,
          ),
        ],
        toolbarHeight: isSmallScreen ? 44 : 48,
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: 12),
                  Text(
                    'Loading clips...',
                    style: TextStyle(color: Colors.grey.shade600, fontSize: isSmallScreen ? 14 : 16),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // Video Player Section - Compact
                if (_controller != null) _buildVideoPlayer(),
                if (_controller != null) _buildPlaybackControls(),

                // Clips List Section
                Expanded(child: _buildClipsList()),
              ],
            ),
    );
  }

  Widget _buildVideoPlayer() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 360;
    final playerHeight = isSmallScreen ? 160.0 : 200.0;

    return Container(
      height: playerHeight,
      width: double.infinity,
      margin: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 8,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: _controller!.value.isInitialized
            ? InteractiveViewer(
                transformationController: _transformationController,
                minScale: 1.0,
                maxScale: 4.0,
                child: AspectRatio(
                  aspectRatio: _controller!.value.aspectRatio,
                  child: VideoPlayer(_controller!),
                ),
              )
            : const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
      ),
    );
  }

  Widget _buildPlaybackControls() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 360;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: isSmallScreen ? 12 : 16),
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // Main Controls - Compact
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _zoomOut,
                icon: const Icon(Icons.zoom_out_rounded),
                iconSize: isSmallScreen ? 20 : 24,
                tooltip: 'Zoom Out',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.grey.shade100,
                  foregroundColor: Colors.grey.shade700,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _previousFrame,
                icon: const Icon(Icons.skip_previous_rounded),
                iconSize: isSmallScreen ? 20 : 24,
                tooltip: 'Previous Frame',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.grey.shade100,
                  foregroundColor: Colors.grey.shade700,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: _isPlaying
                        ? [Colors.red.shade400, Colors.red.shade600]
                        : [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.primaryContainer],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: (_isPlaying ? Colors.red : Theme.of(context).colorScheme.primary).withOpacity(0.3),
                      blurRadius: 8,
                      spreadRadius: 2,
                    ),
                  ],
                ),
                child: IconButton(
                  onPressed: _togglePlayPause,
                  icon: Icon(
                    _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                    color: Colors.white,
                  ),
                  iconSize: isSmallScreen ? 24 : 28,
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: _nextFrame,
                icon: const Icon(Icons.skip_next_rounded),
                iconSize: isSmallScreen ? 20 : 24,
                tooltip: 'Next Frame',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.grey.shade100,
                  foregroundColor: Colors.grey.shade700,
                ),
              ),
              const SizedBox(width: 6),
              IconButton(
                onPressed: _zoomIn,
                icon: const Icon(Icons.zoom_in_rounded),
                iconSize: isSmallScreen ? 20 : 24,
                tooltip: 'Zoom In',
                style: IconButton.styleFrom(
                  backgroundColor: Colors.grey.shade100,
                  foregroundColor: Colors.grey.shade700,
                ),
              ),
            ],
          ),

          const SizedBox(height: 8),

          // Speed Controls - Compact
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: ['0.25x', '0.5x', '1x', '2x'].map((speed) {
                final value = double.parse(speed.replaceAll('x', ''));
                final isSelected = _playbackSpeed == value;
                return Container(
                  margin: const EdgeInsets.symmetric(horizontal: 2),
                  child: InkWell(
                    onTap: () => _setPlaybackSpeed(value),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: isSelected ? Theme.of(context).colorScheme.primary : Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        speed,
                        style: TextStyle(
                          color: isSelected ? Colors.white : Colors.grey.shade700,
                          fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                          fontSize: isSmallScreen ? 10 : 12,
                        ),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: 8),

          // Progress Bar
          if (_controller!.value.isInitialized)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: VideoProgressIndicator(
                _controller!,
                allowScrubbing: true,
                colors: VideoProgressColors(
                  playedColor: Theme.of(context).colorScheme.primary,
                  bufferedColor: Colors.grey.shade300,
                  backgroundColor: Colors.grey.shade200,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildClipsList() {
    final screenSize = MediaQuery.of(context).size;
    final isSmallScreen = screenSize.width < 360;

    if (_clips.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(isSmallScreen ? 16 : 24),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.video_library_outlined,
                size: isSmallScreen ? 32 : 48,
                color: Colors.grey.shade400,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'No clips available',
              style: TextStyle(
                fontSize: isSmallScreen ? 16 : 18,
                fontWeight: FontWeight.w600,
                color: Colors.grey.shade700,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Start recording to create review clips',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.grey.shade500,
                fontSize: isSmallScreen ? 12 : 14,
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(isSmallScreen ? 12 : 16),
      itemCount: _clips.length,
      itemBuilder: (context, index) {
        final clip = _clips[index];
        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: ListTile(
            contentPadding: EdgeInsets.all(isSmallScreen ? 12 : 16),
            leading: Container(
              width: isSmallScreen ? 40 : 50,
              height: isSmallScreen ? 40 : 50,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Theme.of(context).colorScheme.primary, Theme.of(context).colorScheme.primaryContainer],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.play_circle_rounded,
                color: Colors.white,
                size: isSmallScreen ? 20 : 24,
              ),
            ),
            title: Text(
              clip.name,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: isSmallScreen ? 14 : 16,
              ),
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                children: [
                  Icon(
                    Icons.access_time_rounded,
                    size: isSmallScreen ? 12 : 14,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    '${clip.duration}s',
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: isSmallScreen ? 10 : 12,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    Icons.calendar_today_rounded,
                    size: isSmallScreen ? 12 : 14,
                    color: Colors.grey.shade500,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formatTimestamp(clip.timestamp),
                    style: TextStyle(
                      color: Colors.grey.shade600,
                      fontSize: isSmallScreen ? 10 : 12,
                    ),
                  ),
                ],
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => _playClip(clip),
                  icon: const Icon(Icons.play_arrow_rounded),
                  iconSize: isSmallScreen ? 20 : 24,
                  style: IconButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary.withOpacity(0.1),
                    foregroundColor: Theme.of(context).colorScheme.primary,
                  ),
                ),
                IconButton(
                  onPressed: () => _saveClip(clip),
                  icon: const Icon(Icons.save_rounded),
                  iconSize: isSmallScreen ? 20 : 24,
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.green.withOpacity(0.1),
                    foregroundColor: Colors.green,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String _formatTimestamp(DateTime timestamp) {
    return '${timestamp.hour.toString().padLeft(2, '0')}:'
        '${timestamp.minute.toString().padLeft(2, '0')}:'
        '${timestamp.second.toString().padLeft(2, '0')}';
  }

  Future<void> _loadClips() async {
    try {
      final clips = await _apiService.getClips();
      setState(() {
        _clips = clips;
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      _showSnackBar('Failed to load clips: ${e.toString()}', Colors.red);
    }
  }

  Future<void> _playClip(VideoClip clip) async {
    try {
      await _controller?.dispose();
      _controller = VideoPlayerController.networkUrl(
        Uri.parse('http://172.16.127.31:3000/api/video/${clip.filename}'),
      );
      await _controller!.initialize();
      // Reset zoom when loading new clip
      _zoomLevel = 1.0;
      _transformationController.value = Matrix4.identity();
      setState(() {});
      _showSnackBar('Clip loaded: ${clip.name}', Colors.green);
    } catch (e) {
      _showSnackBar('Failed to play clip: ${e.toString()}', Colors.red);
    }
  }

  void _togglePlayPause() {
    if (_controller == null) return;

    setState(() {
      if (_isPlaying) {
        _controller!.pause();
      } else {
        _controller!.play();
      }
      _isPlaying = !_isPlaying;
    });
  }

  void _previousFrame() {
    if (_controller == null) return;

    final currentPosition = _controller!.value.position;
    final frameTime = const Duration(milliseconds: 33); // ~30fps
    final newPosition = Duration(
      milliseconds: (currentPosition.inMilliseconds - frameTime.inMilliseconds)
          .clamp(0, _controller!.value.duration.inMilliseconds),
    );
    _controller!.seekTo(newPosition);
  }

  void _nextFrame() {
    if (_controller == null) return;

    final currentPosition = _controller!.value.position;
    final frameTime = const Duration(milliseconds: 33); // ~30fps
    final newPosition = Duration(
      milliseconds: (currentPosition.inMilliseconds + frameTime.inMilliseconds)
          .clamp(0, _controller!.value.duration.inMilliseconds),
    );
    _controller!.seekTo(newPosition);
  }

  void _setPlaybackSpeed(double speed) {
    setState(() => _playbackSpeed = speed);
    _controller?.setPlaybackSpeed(speed);
  }

  void _zoomIn() {
    setState(() {
      _zoomLevel = (_zoomLevel * 1.2).clamp(1.0, 4.0);
      _transformationController.value = Matrix4.diagonal3Values(_zoomLevel, _zoomLevel, 1.0);
    });
  }

  void _zoomOut() {
    setState(() {
      _zoomLevel = (_zoomLevel / 1.2).clamp(1.0, 4.0);
      _transformationController.value = Matrix4.diagonal3Values(_zoomLevel, _zoomLevel, 1.0);
    });
  }

  Future<void> _saveClip(VideoClip clip) async {
    try {
      await _apiService.saveClip(clip.filename);
      _showSnackBar('Clip saved successfully', Colors.green);
    } catch (e) {
      _showSnackBar('Failed to save clip: ${e.toString()}', Colors.red);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
        ),
      ),
    );
  }
}
