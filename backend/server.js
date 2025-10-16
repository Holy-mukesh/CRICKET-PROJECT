const express = require('express');
const cors = require('cors');
const fs = require('fs-extra');
const path = require('path');
const { spawn } = require('child_process');

const app = express();
const PORT = process.env.PORT || 3000;

// Middleware
app.use(cors());
app.use(express.json());
app.use(express.static('public'));

// Ensure directories exist
const videosDir = path.join(__dirname, 'videos');
const bufferDir = path.join(__dirname, 'buffer');
const clipsDir = path.join(__dirname, 'clips');
const tempDir = path.join(__dirname, 'temp');

[videosDir, bufferDir, clipsDir, tempDir].forEach(dir => {
  fs.ensureDirSync(dir);
});

// Recording state
let recordingState = {
  isRecording: false,
  ballCounter: 1,
  recordingProcess: null,
  startTime: null,
  maxBufferClips: 6, // Fixed buffer size of 6 clips
  maxBalls: null // Will be set to overs * 6
};

// Utility functions
function log(message) {
  console.log(`[${new Date().toISOString()}] ${message}`);
}

function getCricketBallFilename(ballNumber) {
  const over = Math.floor((ballNumber - 1) / 6);
  const ball = ((ballNumber - 1) % 6) + 1;
  return `${over}.${ball}.mp4`;
}

function getBallNumberFromFilename(filename) {
  const match = filename.match(/^(\d+)\.(\d+)\.mp4$/);
  if (!match) return null;
  const over = parseInt(match[1]);
  const ball = parseInt(match[2]);
  return (over - 1) * 6 + ball;
}

function getDeviceString() {
  // Windows: Use DirectShow
  if (process.platform === 'win32') {
    return 'video="USB2.0 HD UVC WebCam":audio="Microphone (USB Audio Device)"';
  }
  // macOS: Use AVFoundation
  else if (process.platform === 'darwin') {
    return '0:0'; // Default camera and microphone
  }
  // Linux: Use ALSA/V4L2
  else {
    return '/dev/video0';
  }
}

function getFfmpegInputArgs() {
  if (process.platform === 'win32') {
    return ['-f', 'dshow', '-i', getDeviceString()];
  } else if (process.platform === 'darwin') {
    return ['-f', 'avfoundation', '-i', getDeviceString()];
  } else {
    return ['-f', 'v4l2', '-i', '/dev/video0', '-f', 'pulse', '-i', 'default'];
  }
}

// API Routes
app.get('/api/status', (req, res) => {
  try {
    const videoFiles = fs.readdirSync(videosDir).filter(f => f.endsWith('.mp4'));
    const clipFiles = fs.readdirSync(clipsDir).filter(f => f.endsWith('.mp4'));

    res.json({
      isRecording: recordingState.isRecording,
      ballCounter: recordingState.ballCounter,
      videoFiles: videoFiles.length,
      clipFiles: clipFiles.length,
      uptime: recordingState.startTime ? Date.now() - recordingState.startTime : 0
    });
  } catch (error) {
    log(`Error getting status: ${error.message}`);
    res.status(500).json({ error: 'Failed to get status' });
  }
});

app.post('/api/recording/start', async (req, res) => {
  try {
    if (recordingState.isRecording) {
      return res.status(400).json({ error: 'Already recording' });
    }

    // Get overs from request body if provided
    const { overs } = req.body;
    if (overs && typeof overs === 'number' && overs > 0) {
      recordingState.maxBalls = overs * 6;
      log(`Setting max balls to ${recordingState.maxBalls} for ${overs} overs`);
    }

    log('Starting recording...');
    recordingState.isRecording = true;
    recordingState.startTime = Date.now();

    // Start the first segment
    await startNextSegment();

    res.json({
      message: 'Recording started',
      timestamp: new Date().toISOString(),
      maxBufferClips: recordingState.maxBufferClips,
      maxBalls: recordingState.maxBalls
    });
  } catch (error) {
    log(`Error starting recording: ${error.message}`);
    recordingState.isRecording = false;
    res.status(500).json({ error: error.message });
  }
});

app.post('/api/recording/stop', (req, res) => {
  try {
    if (!recordingState.isRecording) {
      return res.status(400).json({ error: 'Not recording' });
    }

    log('Stopping recording...');
    stopRecording();

    res.json({
      message: 'Recording stopped',
      timestamp: new Date().toISOString()
    });
  } catch (error) {
    log(`Error stopping recording: ${error.message}`);
    res.status(500).json({ error: error.message });
  }
});

app.get('/api/clips', (req, res) => {
  try {
    const clips = [];
    const bufferFiles = fs.readdirSync(bufferDir)
      .filter(file => file.endsWith('.mp4'))
      .sort((a, b) => {
        const aNum = getBallNumberFromFilename(a) || 0;
        const bNum = getBallNumberFromFilename(b) || 0;
        return bNum - aNum; // Newest first
      });

    bufferFiles.forEach(file => {
      const filePath = path.join(bufferDir, file);
      if (fs.existsSync(filePath)) {
        const stats = fs.statSync(filePath);
        const ballNumber = getBallNumberFromFilename(file);
        clips.push({
          name: file.replace('.mp4', ''),
          filename: file,
          ballNumber: ballNumber,
          duration: 30, // Approximate duration
          timestamp: stats.birthtime.toISOString(),
          size: Math.round(stats.size / 1024 / 1024 * 100) / 100 // Size in MB
        });
      }
    });

    res.json(clips);
  } catch (error) {
    log(`Error getting clips: ${error.message}`);
    res.status(500).json({ error: 'Failed to load clips' });
  }
});

app.post('/api/clips/save', async (req, res) => {
  try {
    const { filename } = req.body;

    if (!filename) {
      return res.status(400).json({ error: 'Filename is required' });
    }

    const sourcePath = path.join(videosDir, filename);
    const timestamp = new Date().toISOString().replace(/[:.]/g, '-');
    const savedFilename = `saved_${timestamp}_${filename}`;
    const destPath = path.join(clipsDir, savedFilename);

    if (!fs.existsSync(sourcePath)) {
      return res.status(404).json({ error: 'Source file not found' });
    }

    await fs.copy(sourcePath, destPath);
    log(`Clip saved: ${savedFilename}`);

    res.json({
      message: 'Clip saved successfully',
      savedAs: savedFilename
    });
  } catch (error) {
    log(`Error saving clip: ${error.message}`);
    res.status(500).json({ error: 'Failed to save clip' });
  }
});

app.get('/api/video/:filename', (req, res) => {
  try {
    const filename = req.params.filename;
    // Check buffer directory first, then videos directory
    let filePath = path.join(bufferDir, filename);
    if (!fs.existsSync(filePath)) {
      filePath = path.join(videosDir, filename);
    }

    if (!fs.existsSync(filePath)) {
      return res.status(404).json({ error: 'Video file not found' });
    }

    const stat = fs.statSync(filePath);
    const fileSize = stat.size;
    const range = req.headers.range;

    if (range) {
      // Handle range requests for video streaming
      const parts = range.replace(/bytes=/, "").split("-");
      const start = parseInt(parts[0], 10);
      const end = parts[1] ? parseInt(parts[1], 10) : fileSize - 1;
      const chunksize = (end - start) + 1;

      const file = fs.createReadStream(filePath, { start, end });
      const head = {
        'Content-Range': `bytes ${start}-${end}/${fileSize}`,
        'Accept-Ranges': 'bytes',
        'Content-Length': chunksize,
        'Content-Type': 'video/mp4',
        'Cache-Control': 'no-cache'
      };

      res.writeHead(206, head);
      file.pipe(res);
    } else {
      // Send entire file
      const head = {
        'Content-Length': fileSize,
        'Content-Type': 'video/mp4',
        'Cache-Control': 'no-cache'
      };

      res.writeHead(200, head);
      fs.createReadStream(filePath).pipe(res);
    }
  } catch (error) {
    log(`Error serving video: ${error.message}`);
    res.status(500).json({ error: 'Failed to serve video' });
  }
});

// Recording functions
async function startNextSegment() {
  if (!recordingState.isRecording) return;

  // Check if we need to delete oldest video (keep only maxBufferClips)
  const bufferFiles = (await fs.readdir(bufferDir)).filter(f => f.endsWith('.mp4'));
  if (bufferFiles.length >= recordingState.maxBufferClips) {
    // Find oldest video by ball number
    const sortedFiles = bufferFiles
      .map(file => ({
        filename: file,
        ballNumber: getBallNumberFromFilename(file) || 0
      }))
      .sort((a, b) => a.ballNumber - b.ballNumber); // Oldest first

    const oldestFile = sortedFiles[0].filename;
    const oldestPath = path.join(bufferDir, oldestFile);
    try {
      await fs.unlink(oldestPath);
      log(`Deleted oldest video: ${oldestFile}`);
    } catch (error) {
      log(`Error deleting oldest video: ${error.message}`);
    }
  }

  // Generate filename for current ball
  const filename = getCricketBallFilename(recordingState.ballCounter);
  const bufferPath = path.join(bufferDir, filename);
  const videosPath = path.join(videosDir, filename);
  log(`Starting segment ${recordingState.ballCounter} (${filename}): ${bufferPath}`);

  // Build FFmpeg command for single file recording
  const ffmpegArgs = [
    '-f', 'dshow',
    '-i', 'video=Integrated Camera',
    '-c:v', 'libx264',
    '-preset', 'fast',
    '-profile:v', 'baseline',      //  Mobile-compatible H.264 profile
    '-level', '3.1',               //  Lower level for better compatibility
    '-pix_fmt', 'yuv420p',         //  Standard pixel format
    '-s', '854x480',               //  Smaller resolution (480p instead of 720p/1080p)
    '-r', '25',                    //  25fps instead of 30fps (more compatible)
    '-crf', '28',                  //  Higher CRF for smaller file size
    '-movflags', 'faststart',      //  Fast start for streaming
    '-c:a', 'aac',                 //  Add audio codec
    '-b:a', '128k',                //  Audio bitrate
    '-t', '30',                    //  Record for 30 seconds
    bufferPath
  ];


  log(`FFmpeg command: ffmpeg ${ffmpegArgs.join(' ')}`);

  // Spawn FFmpeg process
  recordingState.recordingProcess = spawn('ffmpeg', ffmpegArgs);

  recordingState.recordingProcess.stdout.on('data', (data) => {
    // FFmpeg writes to stderr, not stdout
  });

  recordingState.recordingProcess.stderr.on('data', (data) => {
    // You can uncomment this for debugging
    // console.log(`FFmpeg: ${data}`);
  });

  recordingState.recordingProcess.on('close', async (code) => {
    log(`Segment ${recordingState.ballCounter} (${filename}) finished with code ${code}`);

    // Copy the recorded file to videos directory for permanent storage
    try {
      await fs.copy(bufferPath, videosPath);
      log(`Saved permanent copy: ${filename}`);
    } catch (error) {
      log(`Error saving permanent copy: ${error.message}`);
    }

    if (recordingState.isRecording) {
      // Increment ball counter
      recordingState.ballCounter++;

      // Check if we've reached the maximum balls for the overs
      if (recordingState.maxBalls && recordingState.ballCounter > recordingState.maxBalls) {
        log(`Reached maximum balls (${recordingState.maxBalls}), stopping recording`);
        stopRecording();
        return;
      }

      // Start next segment after a brief pause
      setTimeout(() => {
        startNextSegment();
      }, 1000);
    }
  });

  recordingState.recordingProcess.on('error', (error) => {
    log(`FFmpeg error: ${error.message}`);
    if (error.code === 'ENOENT') {
      log('FFmpeg not found. Please install FFmpeg and add it to PATH.');
    }
    recordingState.isRecording = false;
  });
}

function stopRecording() {
  recordingState.isRecording = false;

  if (recordingState.recordingProcess) {
    log('Terminating FFmpeg process...');
    recordingState.recordingProcess.kill('SIGTERM');
    recordingState.recordingProcess = null;
  }

  recordingState.startTime = null;
  recordingState.ballCounter = 1; // Reset for next recording
  recordingState.maxBalls = null; // Reset max balls
}

// Health check endpoint
app.get('/health', (req, res) => {
  res.json({
    status: 'OK',
    timestamp: new Date().toISOString(),
    uptime: process.uptime()
  });
});

// Error handling middleware
app.use((err, req, res, next) => {
  log(`Unhandled error: ${err.message}`);
  res.status(500).json({ error: 'Internal server error' });
});

// Graceful shutdown
process.on('SIGINT', () => {
  log('Shutting down gracefully...');
  stopRecording();
  process.exit(0);
});

process.on('SIGTERM', () => {
  log('Received SIGTERM, shutting down...');
  stopRecording();
  process.exit(0);
});

// Start server
app.listen(PORT, () => {
  log(`Smart Umpire Backend running on port ${PORT}`);
  log(`Platform: ${process.platform}`);
  log('Make sure FFmpeg is installed and accessible from PATH');
  log(`Videos directory: ${videosDir}`);
  log(`Buffer directory: ${bufferDir}`);
  log(`Clips directory: ${clipsDir}`);
});
