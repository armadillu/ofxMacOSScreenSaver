#include "ofApp.h"

#include "ofxScreenSaverParameters.h"

void ofApp::setupParameters() {
#if OF_SAVER_SHOW_OPTIONS
	ADD_SSAVER_PARAM("SpeedPercent", 1, defaultSpeedPercent);
	ADD_SSAVER_PARAM("ImageSizePercent", 2, defaultSizePercent);
#endif
}

void ofApp::supplyWindowSettings(ofxScreenSaverWindowSettings & settings, bool) {
	settings.setGLVersion(OF_SAVER_GL_MAJOR, OF_SAVER_GL_MINOR);
	settings.numSamples = 0;
}

bool ofApp::hasConfigureSheet() {
	return OF_SAVER_SHOW_OPTIONS;
}

void ofApp::reloadSSaverSettings() {
#if OF_SAVER_SHOW_OPTIONS
	setAppearance(std::clamp(GET_SSAVER_PARAM("SpeedPercent").get<int>(), 50, 200),
		std::clamp(GET_SSAVER_PARAM("ImageSizePercent").get<int>(), 20, 50));
#endif
}

void ofApp::setup() {
	ofSetFrameRate(60);
	ofBackground(14, 19, 28);
	image.load("test.png");
}

void ofApp::setAppearance(int speedPercent, int sizePercent) {
	speed = speedPercent / 100.0f;
	sizeFraction = sizePercent / 100.0f;
}

void ofApp::update() {
	motionSeconds += ofGetLastFrameTime() * speed;
}

void ofApp::draw() {
	const float size = std::min(ofGetWidth(), ofGetHeight()) * sizeFraction;
	const float x = ofGetWidth() * (0.5f + 0.28f * std::sin(motionSeconds * 0.8));
	const float y = ofGetHeight() * (0.5f + 0.22f * std::cos(motionSeconds));
	ofSetColor(255);
	if (image.isAllocated()) {
		const float height = size * image.getHeight() / image.getWidth();
		image.draw(x - size / 2, y - height / 2, size, height);
	} else {
		ofDrawCircle(x, y, size / 2);
	}
}
