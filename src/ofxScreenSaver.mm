//
//  ofxScreensaverView.m
//  ofxScreensaver
//
//  Created by Marek Bereza on 06/01/2012.
//  Copyright (c) 2012 __MyCompanyName__. All rights reserved.
//
//  Additions / Modifications by Nick Hardeman.

#import "ofxScreenSaver.h"
#include "ofApp.h"
#include "ofMainLoop.h"
#include "ofxScreenSaverParameters.h"
#include <set>
#include <signal.h>

#define STRINGIZE(x) #x
#define STRINGIZE2(x) STRINGIZE(x)

#ifndef OF_SAVER_ALL_DISPLAYS
#define OF_SAVER_ALL_DISPLAYS 0
#endif
#ifndef OF_SAVER_RETINA
#define OF_SAVER_RETINA 0
#endif

namespace {

NSString * const multiScreenKey = @"MultiScreen";
NSString * const retinaKey = @"wantsRetina";
NSString * const saverWillStopNotification = @"com.apple.screensaver.willstop";
constexpr NSTimeInterval inactiveInterval = 0.25;

void initializeOpenFrameworks() {
	static const bool initialized = [] {
		// ofInit installs standalone-app handlers. AppKit owns the host process.
		const int signals[] = {SIGTERM, SIGQUIT, SIGINT, SIGHUP, SIGABRT};
		struct sigaction actions[std::size(signals)] = {};
		for (size_t i = 0; i < std::size(signals); ++i) {
			sigaction(signals[i], nullptr, &actions[i]);
		}
		ofInit();
		for (size_t i = 0; i < std::size(signals); ++i) {
			sigaction(signals[i], &actions[i], nullptr);
		}
		return true;
	}();
	(void)initialized;
}

// AppKit drives each view separately. Restore the host's current context and
// openFrameworks globals after servicing an individual sketch.
class SaverScope {
public:
	SaverScope(const std::shared_ptr<ofMainLoop> & loop, const of::filesystem::path & dataPath)
	: previousLoop(ofGetMainLoop()), previousDataPath(ofToDataPathFS("", true)),
	  previousContext([NSOpenGLContext currentContext]) {
		ofSetMainLoop(loop);
		ofSetDataPathRoot(dataPath);
	}

	~SaverScope() {
		ofSetMainLoop(previousLoop);
		ofSetDataPathRoot(previousDataPath);
		if (previousContext) {
			[previousContext makeCurrentContext];
		} else {
			[NSOpenGLContext clearCurrentContext];
		}
	}

private:
	std::shared_ptr<ofMainLoop> previousLoop;
	of::filesystem::path previousDataPath;
	NSOpenGLContext * previousContext;
};

NSString * moduleName(Class saverClass) {
#ifdef BUNDLE_IDENTIFIER
	return @ STRINGIZE2(BUNDLE_IDENTIFIER);
#else
	return [NSBundle bundleForClass:saverClass].bundleIdentifier;
#endif
}

NSString * settingsNotification(Class saverClass) {
	return [moduleName(saverClass) stringByAppendingString:@".SettingsChanged"];
}

bool usesItemTags(NSPopUpButton * menu) {
	std::set<NSInteger> tags;
	for (NSMenuItem * item in menu.itemArray) {
		if (item.tag <= 0 || !tags.insert(item.tag).second) {
			return false;
		}
	}
	return tags.size() == menu.numberOfItems && !tags.empty();
}

} // namespace

@implementation SCREENSAVER_MAIN_CLASS

- (ScreenSaverDefaults *)getDefaults {
	return [ScreenSaverDefaults defaultsForModuleWithName:moduleName(self.class)];
}

+ (BOOL)getConfigureBoolean:(NSString *)key {
	return [[ScreenSaverDefaults defaultsForModuleWithName:moduleName(self)] boolForKey:key];
}

+ (int)getConfigureInteger:(NSString *)key {
	return (int)[[ScreenSaverDefaults defaultsForModuleWithName:moduleName(self)] integerForKey:key];
}

- (void)prepareApp {
	if (!app) {
		app = std::make_shared<ofApp>();
	}
	static bool registered = false;
	if (!registered) {
		app->setupParameters();
		registered = true;
	}
}

- (void)recursiveGetControlsInView:(NSView *)view to:(NSMutableArray *)array {
	if ([view isKindOfClass:NSControl.class] && view.tag > 0 && view.tag < 1000) {
		[array addObject:view];
	}
	for (NSView * child in view.subviews) {
		[self recursiveGetControlsInView:child to:array];
	}
}

- (std::map<long,id>)scanAllGui {
	NSMutableArray * controls = [NSMutableArray array];
	[self recursiveGetControlsInView:configSheet.contentView to:controls];
	std::map<long,id> result;
	for (NSControl * control in controls) {
		result[control.tag] = control;
	}
	return result;
}

- (void)moveParamsToGuiValues {
	auto controls = [self scanAllGui];
	for (const auto & [name, param] : ofxScreenSaverParameters::get().getAllParams()) {
		auto control = controls.find(param->tag);
		if (control == controls.end()) continue;
		NSControl * widget = control->second;
		auto & value = param->parameter[SSP_JSON_VALUE_KEY];
		if (value.is_string()) {
			NSString * text = @(value.get_ref<const std::string &>().c_str());
			if ([widget isKindOfClass:NSPopUpButton.class]) {
				NSPopUpButton * menu = (NSPopUpButton *)widget;
				NSInteger index = [menu.menu indexOfItemWithRepresentedObject:text];
				if (index < 0) {
					NSString * fallback = @(param->defaultValue.get_ref<const std::string &>().c_str());
					index = [menu.menu indexOfItemWithRepresentedObject:fallback];
				}
				[menu selectItemAtIndex:index < 0 && menu.numberOfItems ? 0 : index];
			} else {
				widget.stringValue = text;
			}
		} else if ([widget isKindOfClass:NSPopUpButton.class] && value.is_number_integer()) {
			NSPopUpButton * menu = (NSPopUpButton *)widget;
			const NSInteger selected = value.get<int>();
			const NSInteger index = usesItemTags(menu) ? [menu indexOfItemWithTag:selected] : selected;
			if (index >= 0 && index < menu.numberOfItems) {
				[menu selectItemAtIndex:index];
			}
		} else if (value.is_boolean()) {
			widget.intValue = value.get<bool>();
		} else if (value.is_number_integer()) {
			widget.intValue = value.get<int>();
		} else if (value.is_number_float()) {
			widget.doubleValue = value.get<double>();
		}
	}
}

- (void)moveGuiValuesToParams {
	auto controls = [self scanAllGui];
	for (const auto & [name, param] : ofxScreenSaverParameters::get().getAllParams()) {
		auto control = controls.find(param->tag);
		if (control == controls.end()) continue;
		NSControl * widget = control->second;
		auto & value = param->parameter[SSP_JSON_VALUE_KEY];
		if (value.is_string()) {
			id text = [widget isKindOfClass:NSPopUpButton.class]
				? ((NSPopUpButton *)widget).selectedItem.representedObject : widget.stringValue;
			if ([text isKindOfClass:NSString.class]) value = [(NSString *)text UTF8String];
		} else if ([widget isKindOfClass:NSPopUpButton.class] && value.is_number_integer()) {
			NSPopUpButton * menu = (NSPopUpButton *)widget;
			if (menu.selectedItem) {
				value = (int)(usesItemTags(menu) ? menu.selectedTag : menu.indexOfSelectedItem);
			}
		} else if (value.is_boolean()) {
			value = widget.intValue != 0;
		} else if (value.is_number_integer()) {
			value = widget.intValue;
		} else if (value.is_number_float()) {
			value = widget.doubleValue;
		}
	}
}

- (void)loadSettings {
	ScreenSaverDefaults * defaults = [self getDefaults];
	// macOS can reuse a full-screen host after another process saves Options.
	[defaults synchronize];
	bUseMultiScreen = [defaults objectForKey:multiScreenKey] ? [defaults boolForKey:multiScreenKey] : OF_SAVER_ALL_DISPLAYS;
	wantsRetina = [defaults objectForKey:retinaKey] ? [defaults boolForKey:retinaKey] : OF_SAVER_RETINA;
	for (const auto & [name, param] : ofxScreenSaverParameters::get().getAllParams()) {
		NSString * key = @(name.c_str());
		id saved = [defaults objectForKey:key];
		auto & value = param->parameter[SSP_JSON_VALUE_KEY];
		value = param->defaultValue;
		if (value.is_string()) {
			if ([saved isKindOfClass:NSString.class]) value = [(NSString *)saved UTF8String];
			continue;
		}
		if (![saved isKindOfClass:NSNumber.class]) continue;
		if (value.is_boolean()) value = [defaults boolForKey:key] == YES;
		else if (value.is_number_integer()) value = (int)[defaults integerForKey:key];
		else if (value.is_number_float()) value = [defaults doubleForKey:key];
	}
}

- (void)saveSettings {
	ScreenSaverDefaults * defaults = [self getDefaults];
	[defaults setBool:bUseMultiScreen forKey:multiScreenKey];
	[defaults setBool:wantsRetina forKey:retinaKey];
	for (const auto & [name, param] : ofxScreenSaverParameters::get().getAllParams()) {
		NSString * key = @(name.c_str());
		const auto & value = param->parameter[SSP_JSON_VALUE_KEY];
		if (value.is_string()) [defaults setObject:@(value.get_ref<const std::string &>().c_str()) forKey:key];
		else if (value.is_boolean()) [defaults setBool:value.get<bool>() forKey:key];
		else if (value.is_number_integer()) [defaults setInteger:value.get<int>() forKey:key];
		else if (value.is_number_float()) [defaults setDouble:value.get<double>() forKey:key];
	}
	[defaults synchronize];
}

- (BOOL)hasConfigureSheet {
	if (![[NSBundle bundleForClass:self.class] URLForResource:@"ConfigureSheet" withExtension:@"nib"]) {
		return NO;
	}
	[self prepareApp];
	return app->hasConfigureSheet();
}

- (NSWindow *)configureSheet {
	if (![self hasConfigureSheet]) return nil;
	if (!configSheet) {
		NSBundle * bundle = [NSBundle bundleForClass:self.class];
		NSArray * topLevelObjects = nil;
		if (![bundle loadNibNamed:@"ConfigureSheet" owner:self topLevelObjects:&topLevelObjects] || !configSheet) {
			ofLogError("ofxMacOSScreenSaver") << "Could not load ConfigureSheet.nib or connect its configSheet outlet";
			return nil;
		}
	}
	if (!configSheet.sheetParent) {
		[self loadSettings];
		retinaButton.state = wantsRetina ? NSControlStateValueOn : NSControlStateValueOff;
		multiMonitorButton.state = bUseMultiScreen ? NSControlStateValueOn : NSControlStateValueOff;
		[self moveParamsToGuiValues];
	}
	return configSheet;
}

- (IBAction)okClick:(id)sender {
	// Commit the active field editor, leaving the sheet open if validation fails.
	if (![configSheet makeFirstResponder:nil]) return;
	if (retinaButton) wantsRetina = retinaButton.state == NSControlStateValueOn;
	if (multiMonitorButton) bUseMultiScreen = multiMonitorButton.state == NSControlStateValueOn;
	[self moveGuiValuesToParams];
	[self saveSettings];
	[NSNotificationCenter.defaultCenter postNotificationName:settingsNotification(self.class) object:nil];
	[NSApp endSheet:configSheet returnCode:NSModalResponseOK];
}

- (IBAction)cancelClick:(id)sender {
	[NSApp endSheet:configSheet returnCode:NSModalResponseCancel];
}

- (BOOL)shouldRender {
	if (!self.window.isVisible || self.window.isMiniaturized || self.isHiddenOrHasHiddenAncestor) return NO;
	if (self.isPreview) return YES;
	NSScreen * screen = self.window.screen;
	NSNumber * displayID = screen.deviceDescription[@"NSScreenNumber"];
	return screen && (bUseMultiScreen || displayID.unsignedIntValue == CGMainDisplayID());
}

- (void)createSketch {
	if (win || setupFailed || ![self shouldRender] || NSIsEmptyRect(self.bounds)) return;

	initializeOpenFrameworks();
	[self prepareApp];
	[self loadSettings];
	ofxScreenSaverWindowSettings settings(wantsRetina);
	app->supplyWindowSettings(settings, self.isPreview);
	const CGFloat scale = wantsRetina ? self.window.backingScaleFactor : 1;
	settings.setSize(self.bounds.size.width * scale, self.bounds.size.height * scale);
	loop = std::make_shared<ofMainLoop>();
	win = std::make_shared<ofxScreenSaverWindow>();
	SaverScope scope(loop, dataPath);
	loop->addWindow(win);
	win->setup(settings, self);
	if (!win->getGlView() || !win->renderer()) {
		setupFailed = YES;
		win->close();
		win.reset();
		loop.reset();
		app.reset();
		return;
	}
	const NSRect frame = [self.window convertRectToScreen:[self convertRect:self.bounds toView:nil]];
	app->viewCreated(self.isPreview, {float(frame.origin.x), float(frame.origin.y),
		float(frame.size.width), float(frame.size.height)}, win->getUiScale());
	loop->run(win, std::shared_ptr<ofBaseApp>(app));
	app->reloadSSaverSettings();
	[self updateFrameInterval];
}

- (void)updateFrameInterval {
	const auto & events = win->events();
	const double interval = events.getTargetFrameRateEnabled() ? 1.0 / events.getTargetFrameRate() : 1.0 / 60;
	if (self.animationTimeInterval != interval) self.animationTimeInterval = interval;
}

- (void)destroySketch {
	if (!win) return;
	SaverScope scope(loop, dataPath);
	win->makeCurrent();
	loop->exit();
	app.reset();
	win->close();
	win.reset();
	loop.reset();
}

- (void)settingsChanged:(NSNotification *)notification {
	[self loadSettings];
	if (!win) return;
	// The view that saved Options has already updated wantsRetina in okClick:.
	NSOpenGLView * drawable = win->getGlView();
	if (wantsRetina != drawable.wantsBestResolutionOpenGLSurface) {
		[self destroySketch];
		return;
	}
	SaverScope scope(loop, dataPath);
	win->makeCurrent();
	app->reloadSSaverSettings();
}

- (void)saverWillStop:(NSNotification *)notification {
	if (self.isAnimating) {
		NSLog(@"ofxMacOSScreenSaver: stopping %@ after screen saver dismissal", moduleName(self.class));
		[self stopAnimation];
	}
}

- (void)startAnimation {
	if (self.isAnimating) return;
	NSBundle * bundle = [NSBundle bundleForClass:self.class];
	dataPath = [[bundle.resourceURL URLByAppendingPathComponent:@"data" isDirectory:YES] fileSystemRepresentation];
	[self loadSettings];
	[NSNotificationCenter.defaultCenter addObserver:self selector:@selector(settingsChanged:)
		name:settingsNotification(self.class) object:nil];
	if (!self.isPreview) {
		// The legacy host can dismiss the saver without calling stopAnimation.
		[NSDistributedNotificationCenter.defaultCenter addObserver:self selector:@selector(saverWillStop:)
			name:saverWillStopNotification object:nil suspensionBehavior:NSNotificationSuspensionBehaviorDeliverImmediately];
	}
	setupFailed = NO;
	self.animationTimeInterval = 1.0 / 60;
	[self createSketch];
	[super startAnimation];
}

- (void)animateOneFrame {
	if (!self.isAnimating) return;
	if (![self shouldRender]) {
		if (win) {
			[self destroySketch];
			self.needsDisplay = YES;
		}
		if (self.animationTimeInterval != inactiveInterval) self.animationTimeInterval = inactiveInterval;
		return;
	}
	[self createSketch];
	if (!win) return;
	{
		SaverScope scope(loop, dataPath);
		loop->loopOnce();
		[self updateFrameInterval];
	}
	if (win->getWindowShouldClose()) [self stopAnimation];
}

- (void)stopAnimation {
	[NSDistributedNotificationCenter.defaultCenter removeObserver:self name:saverWillStopNotification object:nil];
	[NSNotificationCenter.defaultCenter removeObserver:self name:settingsNotification(self.class) object:nil];
	[super stopAnimation];
	[self destroySketch];
	app.reset();
	self.needsDisplay = YES;
}

- (void)viewWillMoveToWindow:(NSWindow *)newWindow {
	if (newWindow != self.window) {
		[self destroySketch];
		setupFailed = NO;
	}
	[super viewWillMoveToWindow:newWindow];
}

- (void)dealloc {
	[NSDistributedNotificationCenter.defaultCenter removeObserver:self name:saverWillStopNotification object:nil];
	[self destroySketch];
}

- (void)drawRect:(NSRect)rect {
	[NSColor.blackColor setFill];
	NSRectFill(rect);
}

@end
