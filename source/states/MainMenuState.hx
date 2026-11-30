package states;

import core.ClientPrefs;
import core.WideLayout;
import flixel.FlxG;
import flixel.FlxObject;
import flixel.FlxSprite;
import flixel.addons.transition.FlxTransitionableState;
import flixel.effects.FlxFlicker;
import flixel.graphics.frames.FlxAtlasFrames;
import flixel.group.FlxGroup.FlxTypedGroup;
import flixel.text.FlxText;
import flixel.tweens.FlxEase;
import flixel.tweens.FlxTween;
import flixel.util.FlxColor;
import io.newgrounds.NG;
import lime.app.Application;

using StringTools;

class MainMenuState extends MusicBeatState
{
	var curSelected:Int = 0;

	var menuItems:FlxTypedGroup<FlxSprite>;

	// Modern FNF menu atlas: each entry is its own Sparrow atlas
	// (assets/images/mainmenu/<name>.png/.xml) with frames "<name> idle" / "<name> selected".
	var optionShit:Array<String> = ['storymode', 'freeplay', 'options', 'credits'];

	var magenta:FlxSprite;
	var camFollow:FlxObject;

	override function create()
	{
		transIn = FlxTransitionableState.defaultTransIn;
		transOut = FlxTransitionableState.defaultTransOut;

		// FlxG.sound.music can be null when entering via a debug jump that skipped
		// the title intro (which is what starts the menu track). Guard the deref.
		if (FlxG.sound.music == null || !FlxG.sound.music.playing)
		{
			FlxG.sound.playMusic('assets/music/freakyMenu' + TitleState.soundExt);
		}

		persistentUpdate = persistentDraw = true;

		var bg:FlxSprite = new FlxSprite(-80).loadGraphic('assets/images/menuBG.png');
		bg.scrollFactor.x = 0;
		bg.scrollFactor.y = 0.18;
		bg.setGraphicSize(Std.int(bg.width * 1.1));
		bg.updateHitbox();
		bg.antialiasing = true;
		// 宽屏：铺满逻辑画面，避免两侧露出空白
		WideLayout.cover(bg);
		add(bg);

		camFollow = new FlxObject(0, 0, 1, 1);
		add(camFollow);

		magenta = new FlxSprite(-80).loadGraphic('assets/images/menuDesat.png');
		magenta.scrollFactor.x = 0;
		magenta.scrollFactor.y = 0.18;
		magenta.setGraphicSize(Std.int(magenta.width * 1.1));
		magenta.updateHitbox();
		magenta.visible = false;
		magenta.antialiasing = true;
		magenta.color = 0xFFfd719b;
		// 与背景同尺寸，保证叠色时也铺满
		WideLayout.cover(magenta);
		add(magenta);
		// magenta.scrollFactor.set();

		menuItems = new FlxTypedGroup<FlxSprite>();
		add(menuItems);

		for (i in 0...optionShit.length)
		{
			var name:String = optionShit[i];
			var menuItem:FlxSprite = new FlxSprite(0, 50 + (i * 155));
			menuItem.frames = FlxAtlasFrames.fromSparrow('assets/images/mainmenu/' + name + '.png',
				'assets/images/mainmenu/' + name + '.xml');
			menuItem.animation.addByPrefix('idle', name + " idle", 24);
			menuItem.animation.addByPrefix('selected', name + " selected", 24);
			menuItem.animation.play('idle');
			menuItem.ID = i;
			menuItem.screenCenter(X);
			menuItems.add(menuItem);
			menuItem.scrollFactor.set();
			menuItem.antialiasing = true;
		}

		FlxG.camera.follow(camFollow, null, 0.06);

		var versionShit:FlxText = new FlxText(5, FlxG.height - 18, 0, "v" + Application.current.meta.get('version'), 12);
		versionShit.scrollFactor.set();
		versionShit.setFormat("assets/fonts/vcr.ttf", 16, FlxColor.WHITE, LEFT, FlxTextBorderStyle.OUTLINE, FlxColor.BLACK);
		// hinting ON (flixel6 false => ADVANCED/no-hint => blurry)
		versionShit.antialiasing = true;
		add(versionShit);

		// NG.core.calls.event.logEvent('swag').send();

		changeItem();

		super.create();
	}

	var selectedSomethin:Bool = false;

	override function update(elapsed:Float)
	{
		if (FlxG.sound.music.volume < 0.8)
		{
			FlxG.sound.music.volume += 0.5 * FlxG.elapsed;
		}

		if (!selectedSomethin)
		{
			if (controls.UP_P)
			{
				ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt);
				changeItem(-1);
			}

			if (controls.DOWN_P)
			{
				ClientPrefs.playSfx('assets/sounds/scrollMenu' + TitleState.soundExt);
				changeItem(1);
			}

			if (controls.BACK)
			{
				FlxG.switchState(new TitleState());
			}

			if (controls.ACCEPT)
			{
				{
					selectedSomethin = true;
					ClientPrefs.playSfx('assets/sounds/confirmMenu' + TitleState.soundExt);

					FlxFlicker.flicker(magenta, 1.1, 0.15, false);

					menuItems.forEach(function(spr:FlxSprite)
					{
						if (curSelected != spr.ID)
						{
							FlxTween.tween(spr, {alpha: 0}, 0.4, {
								ease: FlxEase.quadOut,
								onComplete: function(twn:FlxTween)
								{
									spr.kill();
								}
							});
						}
						else
						{
							FlxFlicker.flicker(spr, 1, 0.06, false, false, function(flick:FlxFlicker)
							{
								var daChoice:String = optionShit[curSelected];

								switch (daChoice)
								{
									case 'storymode':
										FlxG.switchState(new StoryMenuState());
										trace("Story Menu Selected");
									case 'freeplay':
										FlxG.switchState(new FreeplayState());

										trace("Freeplay Menu Selected");

									case 'options':
										FlxG.switchState(new OptionsMenu());

									case 'credits':
										FlxG.switchState(new CreditsState());
								}
							});
						}
					});
				}
			}
		}

		super.update(elapsed);

		menuItems.forEach(function(spr:FlxSprite)
		{
			spr.screenCenter(X);
		});
	}

	function changeItem(huh:Int = 0)
	{
		curSelected += huh;

		if (curSelected >= menuItems.length)
			curSelected = 0;
		if (curSelected < 0)
			curSelected = menuItems.length - 1;

		var target:FlxSprite = null;

		menuItems.forEach(function(spr:FlxSprite)
		{
			var selected:Bool = (spr.ID == curSelected);

			// The selected atlas frame is much larger than the idle one. Remember
			// the currently rendered size, swap the frame, then start the new frame
			// scaled to that same size and ease it to 1.0. This removes the hard
			// one-frame size jump that makes the menu feel like it 'snaps'.
			var prevW:Float = spr.width;
			var prevH:Float = spr.height;
			// Force the swap: FlxAnimation.play() early-returns if the target anim
			// is already the current one, which would leave frameWidth stale.
			spr.animation.play(selected ? 'selected' : 'idle', true);
			spr.updateHitbox();

			FlxTween.cancelTweensOf(spr.scale);
			var startScale:Float = (prevW > 0 && spr.frameWidth > 0)
				? prevW / spr.frameWidth
				: 1.0;
			var startScaleY:Float = (prevH > 0 && spr.frameHeight > 0)
				? prevH / spr.frameHeight
				: startScale;
			spr.scale.set(startScale, startScaleY);
			spr.updateHitbox();
			FlxTween.tween(spr.scale, {x: 1.0, y: 1.0}, 0.22, {
				ease: FlxEase.quartOut,
				onUpdate: function(_:FlxTween)
				{
					spr.updateHitbox();
				}
			});

			if (selected)
				target = spr;
		});

		// Snap the follow target to the selected item. flixel's own camera lerp
		// (followLerp 0.06, framerate-independent) supplies the glide, so adding a
		// second tween here would only double-smooth it and add input lag.
		if (target != null)
			camFollow.setPosition(target.getGraphicMidpoint().x, target.getGraphicMidpoint().y);
	}
}
