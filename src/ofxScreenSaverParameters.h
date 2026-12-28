//
//  ofxScreenSaverParameters.h
//  ScreenSaverOF
//
//  Created by Oriol Ferrer Mesià on 27/01/2021.
//Copyright © 2021 Oriol Ferrer Mesià. All rights reserved.
//

#pragma once
#include "ofMain.h"


#define SSP_JSON_VALUE_KEY "val"
#define GET_SSAVER_PARAM(a) 						ofxScreenSaverParameters::get().getParam(a)["val"]
#define DOES_SSAVER_PARAM_EXIST(a) 				ofxScreenSaverParameters::get().paramExists(a)
#define GET_SSAVER_PARAM_TYPE(a) 					ofxScreenSaverParameters::getParamTypeName(ofxScreenSaverParameters::get().getParam(a)["val"].type())
#define ADD_SSAVER_PARAM(name, tagID, value) 		ofxScreenSaverParameters::get().addParameter(name, tagID, value)
#define UDPATE_SSAVER_PARAM(nameOrTag, value) 		ofxScreenSaverParameters::get().updateParameter(nameOrTag, value)


class ofxScreenSaverParameters{

public:

	struct Parameter{
		ofJson defaultValue;
		long tag = 0;
		ofJson parameter; //here im being lazy and using an ofJson object as a wildcard container to easily store an int, float, bool or string.
	};

	
	static ofxScreenSaverParameters& get(){
		static ofxScreenSaverParameters instance; // Instantiated on first use.
		return instance;
	}

	static string getParamTypeName(nlohmann::detail::value_t t){
		switch(t){
			case nlohmann::detail::value_t::number_float: return "float";
			case nlohmann::detail::value_t::number_integer: return "int";
			case nlohmann::detail::value_t::boolean: return "bool";
			case nlohmann::detail::value_t::string: return "string";
			default: ofLogError("ofxScreenSaverParameters") << "getParameterType() unkonwn type!" << (int) t;
		}
		return "Unkonwn Type!";
	}

	ofxScreenSaverParameters(){};

	template<typename T>
	bool addParameter(const string & name, int tag, T value){
		auto it = paramsByID.find(tag);
		auto it2 = paramsByName.find(name);

		ofJson test;
		test["test"] = value;
		auto type = test["test"].type();
		if (type != nlohmann::detail::value_t::number_float &&
			type != nlohmann::detail::value_t::number_integer &&
			type != nlohmann::detail::value_t::boolean &&
			type != nlohmann::detail::value_t::string){
			ofLogError("ofxScreenSaverParameters") << "Can't add parameter! Type not supported! Expected int, float, bool or string. " << (int)type ;
			return false;
		}
		if(it == paramsByID.end() && it2 == paramsByName.end()){
			ofLogNotice("ofxScreenSaverParameters") << "Added " << getParamTypeName(type) << " Parameter '" << name << "' with tag " << tag << " and value '" << value << "'";
			auto & param = paramsByName[name];
			param.defaultValue = value;
			param.parameter[SSP_JSON_VALUE_KEY] = value;
			param.tag = tag;
			paramsByID[tag] = &param;
			return true;
		}else{
			ofLogError("ofxScreenSaverParameters") << "Can't add param! Already have one with that tag or name! '" << name << "' tag: " << tag;
			return false;
		}
	}

	// PARAM EXISTS /////////////////////////////////////////////////////////////////////////////

	bool paramExists(long tagID){
		return paramsByID.end() != paramsByID.find(tagID);
	}

	bool paramExists(const string & paramName){
		return paramsByName.end() != paramsByName.find(paramName);
	}


	// GET PARAM ////////////////////////////////////////////////////////////////////////////////

	ofJson& getParam(long tagID){
		auto it = paramsByID.find(tagID);
		if(it != paramsByID.end()){
			Parameter * p = it->second;
			return p->parameter;
		}else{
			ofLogError("ofxScreenSaverParameters") << "can't getParameter with tagID '" << tagID << "' it does not exist!";
		}
		static ofJson j;
		return j;
	}

	ofJson& getParam(const string & paramName){
		auto it = paramsByName.find(paramName);
		if(it != paramsByName.end()){
			return it->second.parameter;
		}else{
			ofLogError("ofxScreenSaverParameters") << "can't getParameter with Name '" << paramName << "' it does not exist!";
		}
		static ofJson j;
		return j;
	}

	// UPDATE PARAM /////////////////////////////////////////////////////////////////////////////

	template<typename T>
	void updateParameter(long tagID, T value){
		auto it = paramsByID.find(tagID);
		if(it != paramsByID.end()){
			Parameter * p = it->second;
			p->parameter[SSP_JSON_VALUE_KEY] = value;
		}else{
			ofLogError("ofxScreenSaverParameters") << "can't updateParameter with tagID '" << tagID << "' it does not exist!";
		}
	}

	template<typename T>
	void updateParameter(const string & paramName, T value){
		auto it = paramsByName.find(paramName);
		if(it != paramsByName.end()){
			it->second.parameter[SSP_JSON_VALUE_KEY] = value;
		}else{
			ofLogError("ofxScreenSaverParameters") << "can't updateParameter named '" << paramName << "' it does not exist!";
		}
	}

	/////////////////////////////////////////////////////////////////////////////////////////////

	std::map<string, Parameter *> getAllParams() {
		std::map<string, Parameter *> result;
		for (auto & [name, param] : paramsByName) result[name] = &param;
		return result;
	}

protected:

	std::map<long, Parameter*> paramsByID; //indexed by tag
	std::map<string, Parameter> paramsByName; //indexed by name

};

