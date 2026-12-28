/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.ui.webui.internal.tdi;

import java.io.IOException;
import java.net.URL;
import java.util.Dictionary;
import java.util.Map;

import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import org.osgi.service.http.HttpContext;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

public class TDIAuthHttpContext implements HttpContext {
	
	/**
	 * Logger.
	 */
	private static final Logger log = LoggerFactory.getLogger(TDIAuthHttpContext.class);
	
	/**
	 *
	 */
	private boolean debug = Boolean.getBoolean("tdiservlet.debug");

	/**
	 * The default HttpContext used for resource/MIME-type delegation.
	 * Stored locally so that getResource() and getMimeType() can delegate
	 * without relying on the super-class chain being fully resolved by javac.
	 */
	private final HttpContext localDefaultHttpContext;

	public TDIAuthHttpContext(HttpContext defaultHttpContext, Dictionary<Object, Object> props) {
		this.localDefaultHttpContext = defaultHttpContext;
	}
	
	public void refresh(Map<String, String> props) {
	}

	@Override
	public String getMimeType(String name) {
		return localDefaultHttpContext != null ? localDefaultHttpContext.getMimeType(name) : null;
	}

	/**
	 * @return null
	 */
	@Override
	public URL getResource(String name) {
		if(name != null && name.indexOf("//") != -1) {
			name = name.replaceAll("//", "/");
		}
		return localDefaultHttpContext != null ? localDefaultHttpContext.getResource(name) : null;
	}

	@Override
	public boolean handleSecurity(HttpServletRequest request, HttpServletResponse response) throws IOException {
		if(debug) {
			log.debug("request=" + request.getRequestURL());
		}
		return true;
	}

}
