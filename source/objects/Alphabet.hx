package objects;

import core.ClientPrefs;
import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxSpriteGroup;
import flixel.math.FlxMath;
import flixel.util.FlxTimer;
import states.TitleState;

using StringTools;

/**
 * Loosley based on FlxTypeText lolol
 */
class Alphabet extends FlxSpriteGroup
{
	public var delay:Float = 0.05;
	public var paused:Bool = false;

	// for menu shit
	public var targetY:Float = 0;
	public var targetAlpha:Float = 1;
	public var isMenuItem:Bool = false;

	/**
	 * 菜单项水平居中（默认关闭，保持暂停菜单等既有界面的原版左侧布局）。
	 * 开启后每一行按自身文字宽度在 [centerLeft, centerRight] 区间内水平居中，
	 * 选中行仍是完全居中；未选中行按原版保留 targetY 的 20px 阶梯缩进，
	 * 但整段缩进以中心为基准左右对称，视觉上不会整体偏左。
	 */
	public var centerBetween(default, set):Bool = false;
	/** 居中区间左缘（逻辑坐标）。 */
	public var centerLeft:Float = 0;
	/** 居中区间右缘（逻辑坐标）。 */
	public var centerRight:Float = 0;
	/** 渲染右缘硬上限：居中后若超出则等比缩小。0 = 不限制。 */
	public var maxRight:Float = 0;

	function set_centerBetween(v:Bool):Bool
	{
		centerBetween = v;
		if (v) snapToCenter();
		return v;
	}

	/** 立即把本行摆到居中位置（避免首帧从 x=0 滑入）。 */
	public function snapToCenter():Void
	{
		if (!centerBetween) return;
		var baseW:Float = width;
		var midX:Float = (centerLeft + centerRight) * 0.5;
		var maxW:Float = baseW;
		if (maxRight > 0)
			maxW = Math.min(maxW, (maxRight - midX) * 2);
		if (centerLeft > 0)
			maxW = Math.min(maxW, (midX - centerLeft) * 2);
		var fitScale:Float = (maxW > 0 && baseW > maxW) ? maxW / baseW : 1;
		scale.set(fitScale, fitScale);
		x = midX - baseW * fitScale * 0.5;
	}

	public var text:String = "";

	var _finalText:String = "";
	var _curText:String = "";

	public var widthOfWords:Float = FlxG.width;

	var yMulti:Float = 1;

	// custom shit
	// amp, backslash, question mark, apostrophy, comma, angry faic, period
	var lastSprite:AlphaCharacter;
	var xPosResetted:Bool = false;
	var lastWasSpace:Bool = false;

	var splitWords:Array<String> = [];

	var isBold:Bool = false;

	public function new(x:Float, y:Float, text:String = "", ?bold:Bool = false, typed:Bool = false)
	{
		super(x, y);

		_finalText = text;
		this.text = text;
		isBold = bold;

		if (text != "")
		{
			if (typed)
			{
				startTypedText();
			}
			else
			{
				addText();
			}
		}
	}

	public function addText()
	{
		doSplitWords();

		var xPos:Float = 0;
		for (character in splitWords)
		{
			// if (character.fastCodeAt() == " ")
			// {
			// }

			if (character == " " || character == "-")
			{
				lastWasSpace = true;
			}

			if (AlphaCharacter.alphabet.indexOf(character.toLowerCase()) != -1)
				// if (AlphaCharacter.alphabet.contains(character.toLowerCase()))
			{
				if (lastSprite != null)
				{
					xPos = lastSprite.x + lastSprite.width;
				}

				if (lastWasSpace)
				{
					xPos += 40;
					lastWasSpace = false;
				}

				// var letter:AlphaCharacter = new AlphaCharacter(30 * loopNum, 0);
				var letter:AlphaCharacter = new AlphaCharacter(xPos, 0);

				if (isBold)
					letter.createBold(character);
				else
				{
					letter.createLetter(character);
				}

				add(letter);

				lastSprite = letter;
			}

			// loopNum += 1;
		}
	}

	function doSplitWords():Void
	{
		splitWords = _finalText.split("");
	}

	public var personTalking:String = 'gf';

	public function startTypedText():Void
	{
		_finalText = text;
		doSplitWords();

		// trace(arrayShit);

		var loopNum:Int = 0;

		var xPos:Float = 0;
		var curRow:Int = 0;

		new FlxTimer().start(0.05, function(tmr:FlxTimer)
		{
			// trace(_finalText.fastCodeAt(loopNum) + " " + _finalText.charAt(loopNum));
			if (_finalText.fastCodeAt(loopNum) == "\n".code)
			{
				yMulti += 1;
				xPosResetted = true;
				xPos = 0;
				curRow += 1;
			}

			if (splitWords[loopNum] == " ")
			{
				lastWasSpace = true;
			}

			#if (haxe >= "4.0.0")
			var isNumber:Bool = AlphaCharacter.numbers.contains(splitWords[loopNum]);
			var isSymbol:Bool = AlphaCharacter.symbols.contains(splitWords[loopNum]);
			#else
			var isNumber:Bool = AlphaCharacter.numbers.indexOf(splitWords[loopNum]) != -1;
			var isSymbol:Bool = AlphaCharacter.symbols.indexOf(splitWords[loopNum]) != -1;
			#end

			if (AlphaCharacter.alphabet.indexOf(splitWords[loopNum].toLowerCase()) != -1 || isNumber || isSymbol)
				// if (AlphaCharacter.alphabet.contains(splitWords[loopNum].toLowerCase()) || isNumber || isSymbol)

			{
				if (lastSprite != null && !xPosResetted)
				{
					lastSprite.updateHitbox();
					xPos += lastSprite.width + 3;
					// if (isBold)
					// xPos -= 80;
				}
				else
				{
					xPosResetted = false;
				}

				if (lastWasSpace)
				{
					xPos += 20;
					lastWasSpace = false;
				}
				// trace(_finalText.fastCodeAt(loopNum) + " " + _finalText.charAt(loopNum));

				// var letter:AlphaCharacter = new AlphaCharacter(30 * loopNum, 0);
				var letter:AlphaCharacter = new AlphaCharacter(xPos, 55 * yMulti);
				letter.row = curRow;
				if (isBold)
				{
					letter.createBold(splitWords[loopNum]);
				}
				else
				{
					if (isNumber)
					{
						letter.createNumber(splitWords[loopNum]);
					}
					else if (isSymbol)
					{
						letter.createSymbol(splitWords[loopNum]);
					}
					else
					{
						letter.createLetter(splitWords[loopNum]);
					}

					letter.x += 90;
				}

				if (FlxG.random.bool(40))
				{
					var daSound:String = "GF_";
					ClientPrefs.playSfx('assets/sounds/' + daSound + FlxG.random.int(1, 4) + TitleState.soundExt, 0.4);
				}

				add(letter);

				lastSprite = letter;
			}

			loopNum += 1;

			tmr.time = FlxG.random.float(0.04, 0.09);
		}, splitWords.length);
	}

	override function update(elapsed:Float)
	{
		if (isMenuItem)
		{
			var scaledY = FlxMath.remapToRange(targetY, 0, 1, 0, 1.3);

			// Framerate-independent smoothing: the old 0.16-per-update lerp
			// snapped at this engine's 1000fps but glided at 60fps. Damping with
			// elapsed keeps the same motion at every framerate.
			var t:Float = 1 - Math.pow(1 - 0.16, elapsed * 60);
			y = FlxMath.lerp(y, (scaledY * 120) + (FlxG.height * 0.48), t);

			if (centerBetween)
			{
				// 每行都按自身文字宽度摆到区间正中。原版那套 targetY*20 的阶梯缩进
				// 在居中布局下会让列表整体向右倾斜，看起来「没居中」，故不再叠加。
				// 超长歌名先按比例缩放到可用区间内，否则会左右溢出屏幕（视觉上重心偏移）。
				var baseW:Float = width; // 未缩放宽度
				var midX:Float = (centerLeft + centerRight) * 0.5;

				// 以屏幕正中为基准居中；再用右缘硬上限 + 左缘留白算出最大允许宽度，
				// 超宽行等比缩小。这样短歌名严格居中，长歌名也不会压到右侧面板。
				var maxW:Float = baseW;
				if (maxRight > 0)
					maxW = Math.min(maxW, (maxRight - midX) * 2);
				if (centerLeft > 0)
					maxW = Math.min(maxW, (midX - centerLeft) * 2);

				var fitScale:Float = (maxW > 0 && baseW > maxW) ? maxW / baseW : 1;
				if (Math.abs(scale.x - fitScale) > 0.001)
				{
					scale.set(fitScale, fitScale);
				}
				// FlxSpriteGroup.width 不随 scale 变化，居中必须显式乘缩放系数。
				x = FlxMath.lerp(x, midX - baseW * fitScale * 0.5, t);
			}
			else
			{
				x = FlxMath.lerp(x, (targetY * 20) + 90, t);
			}

			alpha = FlxMath.lerp(alpha, targetAlpha, t);
		}

		super.update(elapsed);
	}
}

class AlphaCharacter extends FlxSprite
{
	public static var alphabet:String = "abcdefghijklmnopqrstuvwxyz";

	public static var numbers:String = "1234567890";

	public static var symbols:String = "|~#$%()*+-:;<=>@[]^_.,'!?";

	public var row:Int = 0;

	public function new(x:Float, y:Float)
	{
		super(x, y);
		var tex = FlxAtlasFrames.fromSparrow('assets/images/alphabet.png', 'assets/images/alphabet.xml');
		frames = tex;

		antialiasing = true;
	}

	public function createBold(letter:String)
	{
		animation.addByPrefix(letter, letter.toUpperCase() + " bold", 24);
		animation.play(letter);
		updateHitbox();
	}

	public function createLetter(letter:String):Void
	{
		var letterCase:String = "lowercase";
		if (letter.toLowerCase() != letter)
		{
			letterCase = 'capital';
		}

		animation.addByPrefix(letter, letter + " " + letterCase, 24);
		animation.play(letter);
		updateHitbox();

		FlxG.log.add('the row' + row);

		y = (110 - height);
		y += row * 60;
	}

	public function createNumber(letter:String):Void
	{
		animation.addByPrefix(letter, letter, 24);
		animation.play(letter);

		updateHitbox();
	}

	public function createSymbol(letter:String)
	{
		switch (letter)
		{
			case '.':
				animation.addByPrefix(letter, 'period', 24);
				animation.play(letter);
				y += 50;
			case "'":
				animation.addByPrefix(letter, 'apostraphie', 24);
				animation.play(letter);
				y -= 0;
			case "?":
				animation.addByPrefix(letter, 'question mark', 24);
				animation.play(letter);
			case "!":
				animation.addByPrefix(letter, 'exclamation point', 24);
				animation.play(letter);
		}

		updateHitbox();
	}
}
