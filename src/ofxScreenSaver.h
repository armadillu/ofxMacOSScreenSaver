//
//  ofxScreensaverView.h
//  ofxScreensaver
//
//  Created by Marek Bereza on 06/01/2012.
//  Copyright (c) 2012 __MyCompanyName__. All rights reserved.
//
//  Additions / Modifications by Nick Hardeman.


#include "ofMain.h"
#import "ofxScreenSaverGLView.h"
#include "ofxScreenSaverWindow.h"
#import <ScreenSaver/ScreenSaver.h>

class ofApp;
class ofMainLoop;

@interface SCREENSAVER_MAIN_CLASS : ScreenSaverView {

	// add a configure sheet //
	IBOutlet NSPanel* configSheet;
	IBOutlet NSButton* retinaButton;
	IBOutlet NSButton* multiMonitorButton;

	BOOL bUseMultiScreen;
	BOOL wantsRetina;
	BOOL setupFailed;
	std::shared_ptr<ofMainLoop> loop;
	std::shared_ptr<ofxScreenSaverWindow> win;
	std::shared_ptr<ofApp> app;
	of::filesystem::path dataPath;
}


- (ScreenSaverDefaults *) getDefaults;
- (void) loadSettings;
- (void) saveSettings;
- (void) moveGuiValuesToParams;
- (void) moveParamsToGuiValues;

- (void)recursiveGetControlsInView:(NSView *)view to:(NSMutableArray *)array;
- (std::map<long,id>)scanAllGui;

+ (BOOL) getConfigureBoolean : (NSString*)index;
+ (int) getConfigureInteger : (NSString*)index;

- (IBAction)okClick: (id)sender;
- (IBAction)cancelClick:(id)sender;

@end
