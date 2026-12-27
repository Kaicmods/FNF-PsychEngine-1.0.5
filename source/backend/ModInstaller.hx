package backend;

#if sys
import sys.FileSystem;
import sys.io.File;
import haxe.zip.Reader;
import haxe.zip.Entry;
#end

// Instala um mod arrastado para a janela (pasta ou .zip)
class ModInstaller
{
	static var markers:Array<String> = ['pack.json', '_polymod_meta.json', 'data', 'songs', 'weeks', 'characters', 'images',
		'stages', 'scripts', 'shared', 'custom_events', 'custom_notetypes', 'music', 'sounds', 'fonts', 'videos', 'shaders'];

	public static function install(path:String):String
	{
		#if sys
		try
		{
			path = StringTools.replace(path, '\\', '/');
			if(!FileSystem.exists('mods')) FileSystem.createDirectory('mods');

			var file:String = path.substr(path.lastIndexOf('/') + 1);
			if(FileSystem.isDirectory(path))
			{
				if(FileSystem.exists('mods/$file')) return 'Already installed: $file';
				copy(path, 'mods/$file');
				return 'Installed: $file';
			}
			if(!StringTools.endsWith(file.toLowerCase(), '.zip'))
				return 'Only folders and .zip files (extract .rar / .7z first)';
			return unzip(path, file.substr(0, file.length - 4));
		}
		catch(e:Dynamic)
		{
			return 'Could not install: $e';
		}
		#else
		return 'Not available here';
		#end
	}

	#if sys
	static function copy(from:String, to:String)
	{
		FileSystem.createDirectory(to);
		for (file in FileSystem.readDirectory(from))
			if(FileSystem.isDirectory('$from/$file')) copy('$from/$file', '$to/$file');
			else File.copy('$from/$file', '$to/$file');
	}

	static function unzip(path:String, name:String):String
	{
		var input = File.read(path, true);
		var entries:Array<Entry> = [for (entry in Reader.readZip(input)) entry];
		input.close();

		// se o zip tem uma única pasta por fora, usa ela como o mod
		var top:String = null;
		var single:Bool = entries.length > 0;
		for (entry in entries)
		{
			var parts:Array<String> = StringTools.replace(entry.fileName, '\\', '/').split('/');
			if(parts.length < 2 || (top != null && top != parts[0])) single = false;
			if(top == null) top = parts[0];
		}
		var skip:Int = 0;
		if(single && markers.indexOf(top) < 0)
		{
			name = top;
			skip = top.length + 1;
		}
		if(FileSystem.exists('mods/$name')) return 'Already installed: $name';

		for (entry in entries)
		{
			var file:String = StringTools.replace(entry.fileName, '\\', '/').substr(skip);
			// ignora caminhos que tentam sair da pasta do mod
			if(file == '' || file.charAt(0) == '/' || file.indexOf(':') >= 0 || file.split('/').indexOf('..') >= 0) continue;

			var target:String = 'mods/$name/$file';
			var folder:String = target.substr(0, target.lastIndexOf('/'));
			if(!FileSystem.exists(folder)) FileSystem.createDirectory(folder);
			if(!StringTools.endsWith(file, '/')) File.saveBytes(target, Reader.unzip(entry));
		}
		return 'Installed: $name';
	}
	#end
}
