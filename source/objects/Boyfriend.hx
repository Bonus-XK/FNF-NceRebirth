package objects;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.util.FlxTimer;

using StringTools;

class Boyfriend extends Character
{
	public var stunned:Bool = false;

	public function new(x:Float, y:Float, ?char:String = 'bf')
	{
		super(x, y, char, true);
	}

	override function update(elapsed:Float)
	{
		// holdTimer / sing→idle 的保持时长已统一到 Character.update（Meteoric 同款，
		// 用 singDuration 控制），这里只保留 BF 专属的 miss / 死亡动画收尾。
		if (!debugMode)
		{
			syncAnimFlags();

			var cur = animation.curAnim;
			if (cur != null)
			{
				if (missAnim && cur.finished)
				{
					playAnim('idle', true, false, 10);
				}

				if (cur.name == 'firstDeath' && cur.finished)
				{
					playAnim('deathLoop');
				}
			}
		}

		super.update(elapsed);
	}
}
