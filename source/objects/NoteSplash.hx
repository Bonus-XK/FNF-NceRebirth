package objects;

import flixel.FlxG;
import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.math.FlxMath;

/**
 * The little burst that pops on the receptor when a note is hit.
 *
 * Uses the official `noteSplashes` atlas: "note impact 1/2 <colour>", four
 * frames each.
 *
 * Splash sprites are pooled (one per lane, created once by PlayState) and
 * repositioned/replayed per hit — never destroyed. Two reasons:
 *  - parsing the atlas XML on every hit was the hitch players felt on every
 *    keypress; the FlxAtlasFrames are parsed once and shared,
 *  - a destroyed sprite tears down its current FlxFrame, which belongs to the
 *    shared atlas — reusing that frame afterwards is a segfault.
 *
 * The fade is done manually in update() instead of a tween so a reused splash
 * can simply reset its state.
 */
class NoteSplash extends FlxSprite
{
	static var COLORS:Array<String> = ['purple', 'blue', 'green', 'red'];
	static var cachedFrames:FlxAtlasFrames;

	/** Total seconds the burst stays visible. */
	static inline var LIFE:Float = 0.3;

	var lifeLeft:Float = 0;

	public function new(noteData:Int)
	{
		super(0, 0);

		if (cachedFrames == null)
			cachedFrames = FlxAtlasFrames.fromSparrow('assets/images/noteSplashes.png', 'assets/images/noteSplashes.xml');
		frames = cachedFrames;

		// register both impact variants per colour up front; play() only picks one
		var color:String = COLORS[Std.int(Math.abs(noteData)) % COLORS.length];
		for (v in 1...3)
			animation.addByPrefix('splash$v', 'note impact $v $color', 24, false);

		antialiasing = true;
		scrollFactor.set();
		visible = false;
		active = false;
	}

	/** Restarts the burst on a receptor. */
	public function play(x:Float, y:Float, noteData:Int):Void
	{
		var color:String = COLORS[Std.int(Math.abs(noteData)) % COLORS.length];
		animation.play('splash' + FlxG.random.int(1, 2), true);

		this.x = x;
		this.y = y;
		alpha = 1;
		lifeLeft = LIFE;
		visible = true;
		active = true;
	}

	override public function update(elapsed:Float):Void
	{
		super.update(elapsed);

		if (lifeLeft > 0)
		{
			lifeLeft -= elapsed;
			alpha = FlxMath.bound(lifeLeft / LIFE, 0, 1);
			if (lifeLeft <= 0)
			{
				visible = false;
				active = false;
			}
		}
	}

	override public function destroy():Void
	{
		// FlxSprite.destroy() tears down _frame — a FlxFrame object that belongs
		// to the SHARED atlas. Dropping the reference first keeps the atlas
		// intact for the next song.
		@:privateAccess _frame = null;
		super.destroy();
	}
}
