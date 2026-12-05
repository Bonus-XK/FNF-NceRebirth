package objects;

import flixel.FlxSprite;
import flixel.graphics.frames.FlxAtlasFrames;
import core.CoolUtil;

class BackgroundGirls extends FlxSprite
{
	public function new(x:Float, y:Float)
	{
		super(x, y);

		// BG fangirls dissuaded
		frames = FlxAtlasFrames.fromSparrow('assets/images/weeb/bgFreaks.png', 'assets/images/weeb/bgFreaks.xml');

		animation.addByIndices('danceLeft', 'BG girls group', CoolUtil.numberArray(14), "", 24, false);
		animation.addByIndices('danceRight', 'BG girls group', CoolUtil.numberArray(30, 15), "", 24, false);

		animation.play('danceLeft');
	}

	var danceDir:Bool = false;
	var scared:Bool = false;

	public function getScared():Void
	{
		scared = true;
		applyAnims();
		dance();
	}

	/** BG Freaks Expression 事件：在开心/害怕两套动画间切换。 */
	public function swapDanceType():Void
	{
		scared = !scared;
		applyAnims();
		dance();
	}

	/** 快速重开时恢复到构造完成态（事件重放会再切到正确表情）。 */
	public function resetState():Void
	{
		scared = false;
		danceDir = false;
		applyAnims();
		animation.play('danceLeft', true);
	}

	function applyAnims():Void
	{
		var prefix:String = scared ? 'BG fangirls dissuaded' : 'BG girls group';
		animation.addByIndices('danceLeft', prefix, CoolUtil.numberArray(14), "", 24, false);
		animation.addByIndices('danceRight', prefix, CoolUtil.numberArray(30, 15), "", 24, false);
	}

	public function dance():Void
	{
		danceDir = !danceDir;

		if (danceDir)
			animation.play('danceRight', true);
		else
			animation.play('danceLeft', true);
	}
}
