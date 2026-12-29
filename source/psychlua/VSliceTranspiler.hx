package psychlua;

// Transforma as classes de um .hxc do V-Slice em scripts soltos, que o HScript consegue rodar.
class VSliceTranspiler
{
	public static function classes(source:String):Array<{name:String, base:String, code:String, menu:Bool}>
	{
		var clean:String = stripComments(source);
		var header:EReg = ~/class\s+([A-Za-z0-9_]+)\s+extends\s+([A-Za-z0-9_.]+)[^{]*\{/;
		var list:Array<{name:String, base:String, code:String, menu:Bool}> = [];
		var from:Int = 0;
		while(header.matchSub(clean, from))
		{
			var pos = header.matchedPos();
			var start:Int = pos.pos + pos.len;
			var depth:Int = 1;
			var i:Int = start;
			while(i < clean.length && depth > 0)
			{
				var c:String = clean.charAt(i);
				if(c == '"' || c == "'") i = skipString(clean, i);
				else if(c == '{') depth++;
				else if(c == '}') depth--;
				i++;
			}
			var body:String = clean.substring(start, i - 1);
			// 'super(..., {state: MainMenuState})': módulo que só vale num menu
			var state:EReg = ~/\bstate\s*:\s*([A-Za-z]*State)\b/;
			var menu:Bool = state.match(body) && state.matched(1) != 'PlayState';
			body = ~/\b((public|private|override|static|inline)\s+)+(?=(var|final|function)\b)/g.replace(body, '');
			body = ~/\bfinal\s+/g.replace(body, 'var ');
			// propriedades 'var x(default, set)' viram variáveis comuns (o HScript não tem get/set)
			body = ~/\bvar\s+([A-Za-z0-9_]+)\s*\(\s*(get|set|default|null|never)\s*,\s*(get|set|default|null|never)\s*\)/g.replace(body, 'var $1');
			body = ~/\bfunction\s+new\s*\(/g.replace(body, 'function __new(');
			// 'null;' mantém válido um 'if (...) ...; else super.x();'
			body = ~/\bsuper\s*\.\s*[A-Za-z0-9_]+\s*\([^;]*\)\s*;/g.replace(body, 'null;');
			// o Flixel do Psych não tem o sinal onFrameChange
			body = ~/((?:getNamedProp\([^()]*\)|[A-Za-z_][A-Za-z0-9_]*)(?:\??\.[A-Za-z_][A-Za-z0-9_]*)*?)\??\.animation\??\.onFrameChange\??\.add\(/g.replace(body, '__onFrame($1, ');
			// no V-Slice o zIndex vem do próprio objeto
			body = ~/getDad\(\)\s*\+/g.replace(body, 'getDad().zIndex +');
			body = ~/\bhealthBarBG\s*-/g.replace(body, 'healthBarBG.zIndex -');
			body = ~/\bsuper\s*\(\s*(['"][^'"]*['"])[^;]*;/g.replace(body, '__id = $1;');
			body = ~/\bsuper\s*\([^;]*\)\s*;/g.replace(body, '');
			var create:String = body.indexOf('function __new(') >= 0 ? '\n__new();\n' : '';
			list.push({name: header.matched(1), base: header.matched(2), code: '__id = null;\n' + ownFields(members(body)) + create, menu: menu});
			from = i;
		}
		return list;
	}

	// no HScript, um 'var' solto some depois da execução: as variáveis da classe viram atribuições
	static function members(body:String):String
	{
		var declaration:EReg = ~/^var\s+([A-Za-z0-9_]+)\s*(:[^=;]*)?(=|;)/;
		var out:StringBuf = new StringBuf();
		var depth:Int = 0;
		var i:Int = 0;
		var last:Int = 0;
		while(i < body.length)
		{
			var c:String = body.charAt(i);
			if(c == '"' || c == "'") i = skipString(body, i);
			else if(c == '{' || c == '(' || c == '[') depth++;
			else if(c == '}' || c == ')' || c == ']') depth--;
			else if(depth == 0 && c == 'v' && (i == 0 || !~/[A-Za-z0-9_]/.match(body.charAt(i - 1))) && declaration.match(body.substr(i, 200)))
			{
				out.add(body.substring(last, i));
				out.add(declaration.matched(1) + (declaration.matched(3) == '=' ? ' =' : ' = null;'));
				i += declaration.matched(0).length;
				last = i;
				continue;
			}
			i++;
		}
		out.add(body.substring(last));
		return out.toString();
	}

	// this.campo da própria classe vira variável solta; o que é herdado vai para o objeto 'self'
	static function ownFields(body:String):String
	{
		var names:Map<String, Bool> = [];
		for (pattern in [~/\bfunction\s+([A-Za-z0-9_]+)/, ~/(?:^|\n)[ \t]*([A-Za-z0-9_]+)[ \t]*=[^=]/, ~/\bvar\s+([A-Za-z0-9_]+)/])
		{
			var rest:String = body;
			while(pattern.match(rest))
			{
				names.set(pattern.matched(1), true);
				rest = pattern.matchedRight();
			}
		}
		return ~/\bthis\s*\.\s*([A-Za-z0-9_]+)/g.map(body, function(found:EReg)
			return names.exists(found.matched(1)) ? found.matched(1) : 'self.' + found.matched(1));
	}

	static function skipString(text:String, start:Int):Int
	{
		var quote:String = text.charAt(start);
		var i:Int = start + 1;
		while(i < text.length && text.charAt(i) != quote)
			i += text.charAt(i) == '\\' ? 2 : 1;
		return i;
	}

	static function stripComments(text:String):String
	{
		var out:StringBuf = new StringBuf();
		var i:Int = 0;
		var last:Int = 0;
		while(i < text.length)
		{
			var c:String = text.charAt(i);
			if(c == '"' || c == "'") i = skipString(text, i) + 1;
			else if(c == '/' && (text.charAt(i + 1) == '/' || text.charAt(i + 1) == '*'))
			{
				out.add(text.substring(last, i));
				var line:Bool = text.charAt(i + 1) == '/';
				var end:Int = text.indexOf(line ? '\n' : '*/', i + 2);
				i = end < 0 ? text.length : end + (line ? 0 : 2);
				last = i;
			}
			else i++;
		}
		out.add(text.substring(last));
		return out.toString();
	}
}
