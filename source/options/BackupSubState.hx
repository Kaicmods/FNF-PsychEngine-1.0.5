package options;

import backend.Highscore;

#if sys
import sys.FileSystem;
import sys.io.File;
#end

// Salva e restaura configurações, teclas e pontuações
class BackupSubState extends MusicBeatSubstate
{
	static var FILE:String = 'backups/backup.dat';
	var selected:Int = 0;
	var confirm:Bool = false;
	var text:FlxText;
	var message:String = '';

	public function new()
	{
		super();
		add(new FlxSprite().makeGraphic(FlxG.width, FlxG.height, 0xFF15122B));
		text = new FlxText(0, 200, FlxG.width, '', 30);
		text.setFormat(Paths.font('vcr.ttf'), 30, FlxColor.WHITE, CENTER);
		add(text);
		refresh();
	}

	function refresh()
	{
		var names:Array<String> = [Language.getPhrase('backup_create', 'Create backup'), Language.getPhrase('backup_restore', 'Restore backup')];
		text.text = [for (i => name in names) (i == selected ? '> $name <' : name)].join('\n\n') + '\n\n\n' + message;
	}

	function makeBackup():String
	{
		#if sys
		try
		{
			var prefs:Map<String, Dynamic> = [];
			for (key in Reflect.fields(ClientPrefs.data))
				prefs.set(key, Reflect.field(ClientPrefs.data, key));

			var data:Dynamic = {prefs: prefs, keys: ClientPrefs.keyBinds, pads: ClientPrefs.gamepadBinds,
				songs: Highscore.songScores, ratings: Highscore.songRating, weeks: Highscore.weekScores};
			if(!FileSystem.exists('backups')) FileSystem.createDirectory('backups');
			File.saveContent(FILE, haxe.Serializer.run(data));
			return Language.getPhrase('backup_saved', 'Saved: backups/backup.dat');
		}
		catch(e:Dynamic)
			return 'Error: $e';
		#else
		return '';
		#end
	}

	function restore():String
	{
		#if sys
		try
		{
			if(!FileSystem.exists(FILE)) return Language.getPhrase('backup_none', 'No backup found');
			var data:Dynamic = haxe.Unserializer.run(File.getContent(FILE));

			var prefs:Map<String, Dynamic> = data.prefs;
			for (key => value in prefs)
				if(Reflect.hasField(ClientPrefs.data, key)) Reflect.setField(ClientPrefs.data, key, value);
			ClientPrefs.keyBinds = data.keys;
			ClientPrefs.gamepadBinds = data.pads;
			Highscore.songScores = data.songs;
			Highscore.songRating = data.ratings;
			Highscore.weekScores = data.weeks;

			FlxG.save.data.songScores = Highscore.songScores;
			FlxG.save.data.songRating = Highscore.songRating;
			FlxG.save.data.weekScores = Highscore.weekScores;
			ClientPrefs.saveSettings();
			return Language.getPhrase('backup_restored', 'Restored! Restart the game.');
		}
		catch(e:Dynamic)
			return 'Error: $e';
		#else
		return '';
		#end
	}

	override function update(elapsed:Float)
	{
		super.update(elapsed);
		if(controls.UI_UP_P || controls.UI_DOWN_P)
		{
			selected = 1 - selected;
			confirm = false;
			message = '';
			refresh();
		}
		if(controls.ACCEPT)
		{
			if(selected == 0) message = makeBackup();
			else if(!confirm)
			{
				confirm = true; // restaurar substitui os dados atuais
				message = Language.getPhrase('backup_confirm', 'This replaces your current data. ENTER again to confirm.');
			}
			else
			{
				message = restore();
				confirm = false;
			}
			refresh();
		}
		if(controls.BACK) close();
	}
}
