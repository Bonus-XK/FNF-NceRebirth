package objects;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.tweens.FlxTween;

/**
 * The little burst that pops on the receptor when a note is hit.
 *
 * Uses the official `noteSplashes` atlas: "note impact 1/2 <colour>", four
 * frames each. It fades and destroys itself shortly after spawning, so the play
 * state can just spawn and forget.
 */
class NoteSplash extends FlxSprite
{
	static var COLORS:Array<String> = ['purple', 'blue', 'green', 'red'];

	public function new(x:Float, y:Float, noteData:Int)
	{
		super(x, y);

		frames = FlxAtlasFrames.fromSparrow('assets/images/noteSplashes.png', 'assets/images/noteSplashes.xml');

		var color:String = COLORS[Std.int(Math.abs(noteData)) % COLORS.length];
		var anim:String = 'note impact ' + FlxG.random.int(1, 2) + ' ' + color;

		animation.addByPrefix('splash', anim, 24, false);
		animation.play('splash');

		antialiasing = true;
		scrollFactor.set();

		FlxTween.tween(this, {alpha: 0}, 0.12, {
			startDelay: 0.18,
			onComplete: function(twn:FlxTween)
			{
				destroy();
			}
		});
	}
}
