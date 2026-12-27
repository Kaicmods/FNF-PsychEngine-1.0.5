package backend;

#if sys
import sys.FileSystem;
import sys.io.Process;
#end

// Grava o replay em MP4 1080p usando o ffmpeg.exe ao lado do jogo
class VideoExport
{
	#if sys
	static var recorder:Process = null;
	static var temp:String = 'replays/videos/_temp.mp4';
	#end

	public static function start():String
	{
		#if (sys && windows)
		if(!FileSystem.exists('ffmpeg.exe')) return 'MP4: put ffmpeg.exe next to PsychEngine.exe';
		try
		{
			if(!FileSystem.exists('replays/videos')) FileSystem.createDirectory('replays/videos');
			recorder = new Process('ffmpeg.exe', ['-y', '-loglevel', 'quiet', '-f', 'gdigrab', '-framerate', '60',
				'-draw_mouse', '0', '-i', 'desktop',
				'-vf', 'scale=1920:1080:force_original_aspect_ratio=decrease,pad=1920:1080:(ow-iw)/2:(oh-ih)/2',
				'-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '20', '-pix_fmt', 'yuv420p', temp]);
			return null; // gravando
		}
		catch(e:Dynamic)
			return 'MP4 failed: $e';
		#else
		return 'MP4 export only works on Windows';
		#end
	}

	// song = null: cancela. length = duração da música em ms
	public static function stop(?song:String, length:Float = 0)
	{
		#if sys
		if(recorder == null) return;
		try
		{
			recorder.stdin.writeString('q\n');
			recorder.stdin.flush();
			recorder.exitCode();
			recorder.close();
			if(song != null && FileSystem.exists(temp)) mix(song, length / 1000);
		}
		catch(e:Dynamic)
			trace('VideoExport: $e');
		recorder = null;
		#end
	}

	#if sys
	static function mix(song:String, seconds:Float)
	{
		var folder:String = 'songs/${Paths.formatToSongPath(song)}';
		var audios:Array<String> = [];
		for (name in ['Inst', 'Voices', 'Voices-Player', 'Voices-Opponent'])
		{
			var file:String = 'assets/$folder/$name.ogg';
			#if MODS_ALLOWED
			var modded:String = Paths.modFolders('$folder/$name.ogg');
			if(FileSystem.exists(modded)) file = modded;
			#end
			if(FileSystem.exists(file)) audios.push(file);
		}

		// os últimos segundos do vídeo são exatamente a música
		var args:Array<String> = ['-y', '-loglevel', 'quiet', '-sseof', '-$seconds', '-i', temp];
		for (file in audios)
		{
			args.push('-i');
			args.push(file);
		}
		if(audios.length > 0)
		{
			var inputs:String = [for (i in 0...audios.length) '[${i + 1}:a]'].join('');
			args = args.concat(['-filter_complex', '${inputs}amix=inputs=${audios.length}:duration=longest:normalize=0[a]',
				'-map', '0:v', '-map', '[a]', '-c:a', 'aac', '-b:a', '192k']);
		}
		var name:String = 'replays/videos/${Paths.formatToSongPath(song)}-${Std.int(Date.now().getTime() / 1000)}.mp4';
		args = args.concat(['-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-t', '$seconds', name]);
		new Process('ffmpeg.exe', args); // termina em segundo plano
	}
	#end
}
