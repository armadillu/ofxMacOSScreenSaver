#pragma once

#include "ofMain.h"

#include "ofxScreenSaverApp.h"
class ofApp : public ofxScreenSaverApp {
public:
	void setup() override;
	void update() override;
	void draw() override;

	static constexpr int defaultSpeedPercent = 100;
	static constexpr int defaultSizePercent = 35;
	void setupParameters() override;
	void supplyWindowSettings(ofxScreenSaverWindowSettings & settings, bool isPreview) override;
	bool hasConfigureSheet() override;
	void reloadSSaverSettings() override;

private:
	void setAppearance(int speedPercent, int sizePercent);
	ofImage image;
	double motionSeconds = 0.0;
	float speed = defaultSpeedPercent / 100.0f;
	float sizeFraction = defaultSizePercent / 100.0f;
};
