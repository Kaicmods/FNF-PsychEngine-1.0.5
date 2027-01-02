package backend;

#if sys
import sys.FileSystem;
#end

class ModDetector
{
	// folder = nome da pasta dentro de mods/
	public static function detect(folder:String):String
	{
		#if (MODS_ALLOWED && sys)
		var root:String = Paths.mods(folder);
		if (!isDir(root)) return 'Desconhecido';

		var psych:Int = 0;
		var vslice:Int = 0;
		var codename:Int = 0;

		// V-Slice
		if (has(root, '_polymod_meta.json')) vslice += 10;
		if (isDir('$root/data/songs')) vslice += 3;
		if (hasExt('$root/scripts', '.hxc', 4)) vslice += 5;

		// Codename
		if (has(root, 'data/config/modpack.ini')) codename += 10;
		if (hasExt('$root/data/characters', '.xml', 2)) codename += 4;
		if (hasExt('$root/data/stages', '.xml', 2)) codename += 4;
		if (isDir('$root/songs'))
			for (song in FileSystem.readDirectory('$root/songs'))
				if (has(root, 'songs/$song/meta.json') || isDir('$root/songs/$song/charts'))
				{
					codename += 5;
					break;
				}

		// Psych
		if (has(root, 'pack.json')) psych += 6;
		if (hasExt(root, '.lua', 4)) psych += 5;
		if (hasExt('$root/weeks', '.json', 1)) psych += 4;
		if (hasExt('$root/characters', '.json', 1)) psych += 4;

		var best:Int = Std.int(Math.max(psych, Math.max(vslice, codename)));
		if (best == 0) return 'Desconhecido';
		if (best == vslice) return 'V-Slice';
		if (best == codename) return 'Codename';
		return 'Psych';
		#else
		return 'Desconhecido';
		#end
	}

	#if sys
	static function isDir(path:String):Bool
		return FileSystem.exists(path) && FileSystem.isDirectory(path);

	static function has(root:String, file:String):Bool
		return FileSystem.exists('$root/$file');

	// Procura uma extensao, descendo ate "depth" niveis de pastas
	static function hasExt(path:String, ext:String, depth:Int):Bool
	{
		if (!isDir(path)) return false;
		for (item in FileSystem.readDirectory(path))
		{
			var full:String = '$path/$item';
			if (FileSystem.isDirectory(full))
			{
				if (depth > 0 && hasExt(full, ext, depth - 1)) return true;
			}
			else if (StringTools.endsWith(item.toLowerCase(), ext)) return true;
		}
		return false;
	}
	#end
}
