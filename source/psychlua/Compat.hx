package psychlua;

// Nomes usados por mods da 0.6.3 / 0.7.3
class Compat
{
	static var packages:Map<String, Array<String>> = [
		'backend' => ['ClientPrefs', 'Conductor', 'CoolUtil', 'Paths', 'Highscore', 'Mods', 'Difficulty', 'WeekData', 'MusicBeatState', 'Controls'],
		'states' => ['PlayState', 'FreeplayState', 'MainMenuState', 'StoryMenuState', 'TitleState', 'LoadingState'],
		'objects' => ['Note', 'StrumNote', 'NoteSplash', 'Character', 'HealthIcon', 'Alphabet', 'BGSprite'],
		'substates' => ['GameOverSubstate', 'PauseSubState'],
		'psychlua' => ['FunkinLua']
	];

	public static function resolveClass(name:String):Class<Dynamic>
	{
		var result:Class<Dynamic> = Type.resolveClass(name);
		if(result != null || name == null) return result;

		if(name == 'Boyfriend') name = 'Character';
		for (pack => classes in packages)
			if(classes.contains(name))
				return Type.resolveClass('$pack.$name');
		return null;
	}

	// 0.6.3: ClientPrefs.downScroll -> ClientPrefs.data.downScroll
	public static function variable(target:Dynamic, name:String):String
	{
		if(target != backend.ClientPrefs) return name;

		var root:String = name.split('.')[0];
		if(root == 'globalAntialiasing') return 'data.antialiasing';
		if(Reflect.hasField(backend.ClientPrefs.data, root) && !Type.getClassFields(backend.ClientPrefs).contains(root))
			return 'data.$name';
		return name;
	}
}
