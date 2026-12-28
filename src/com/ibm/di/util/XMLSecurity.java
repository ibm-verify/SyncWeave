/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.util;

import javax.xml.XMLConstants;
import javax.xml.parsers.DocumentBuilderFactory;
import javax.xml.parsers.SAXParserFactory;
import javax.xml.stream.XMLInputFactory;
import javax.xml.validation.SchemaFactory;
import javax.xml.validation.Validator;

/**
 * Hardens XML parser factories against XXE (XML External Entity) attacks.
 * <p>
 * External general/parameter entities and external DTD loading are switched
 * off and secure processing is turned on. DOCTYPE declarations are still
 * accepted, so documents with an internal DTD keep working.
 * <p>
 * A setting that the parser implementation does not recognise is skipped.
 * When a factory is validating, only external general entities are blocked:
 * validation needs the external DTD, and secure processing would block it.
 */
public final class XMLSecurity {

	private static final String LOAD_EXTERNAL_DTD = "http://apache.org/xml/features/nonvalidating/load-external-dtd";
	private static final String EXTERNAL_GENERAL_ENTITIES = "http://xml.org/sax/features/external-general-entities";
	private static final String EXTERNAL_PARAMETER_ENTITIES = "http://xml.org/sax/features/external-parameter-entities";

	private XMLSecurity() {
	}

	public static DocumentBuilderFactory harden(DocumentBuilderFactory dbf) {
		boolean validating = dbf.isValidating();
		setFeature(dbf, EXTERNAL_GENERAL_ENTITIES, false);
		if (!validating) {
			setFeature(dbf, XMLConstants.FEATURE_SECURE_PROCESSING, true);
			setFeature(dbf, EXTERNAL_PARAMETER_ENTITIES, false);
			setFeature(dbf, LOAD_EXTERNAL_DTD, false);
		}
		dbf.setXIncludeAware(false);
		return dbf;
	}

	public static SAXParserFactory harden(SAXParserFactory spf) {
		boolean validating = spf.isValidating();
		setFeature(spf, EXTERNAL_GENERAL_ENTITIES, false);
		if (!validating) {
			setFeature(spf, XMLConstants.FEATURE_SECURE_PROCESSING, true);
			setFeature(spf, EXTERNAL_PARAMETER_ENTITIES, false);
			setFeature(spf, LOAD_EXTERNAL_DTD, false);
		}
		spf.setXIncludeAware(false);
		return spf;
	}

	public static XMLInputFactory harden(XMLInputFactory xif) {
		setProperty(xif, XMLInputFactory.IS_SUPPORTING_EXTERNAL_ENTITIES, Boolean.FALSE);
		return xif;
	}

	public static SchemaFactory harden(SchemaFactory sf) {
		try {
			sf.setProperty(XMLConstants.ACCESS_EXTERNAL_DTD, "");
		} catch (Exception e) {
			// not supported by this implementation
		}
		return sf;
	}

	public static Validator harden(Validator validator) {
		try {
			validator.setProperty(XMLConstants.ACCESS_EXTERNAL_DTD, "");
		} catch (Exception e) {
			// not supported by this implementation
		}
		return validator;
	}

	private static void setFeature(DocumentBuilderFactory dbf, String feature, boolean value) {
		try {
			dbf.setFeature(feature, value);
		} catch (Exception e) {
			// not supported by this implementation
		}
	}

	private static void setFeature(SAXParserFactory spf, String feature, boolean value) {
		try {
			spf.setFeature(feature, value);
		} catch (Exception e) {
			// not supported by this implementation
		}
	}

	private static void setProperty(XMLInputFactory xif, String property, Object value) {
		try {
			xif.setProperty(property, value);
		} catch (Exception e) {
			// not supported by this implementation
		}
	}
}
