/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.ui.webui.internal.tdi;

import java.util.HashSet;
import java.util.Set;

import jakarta.ws.rs.core.Application;

import com.ibm.di.ui.webui.internal.AppInitializer;
import com.ibm.di.ui.webui.internal.CustomMedia2JaxbJSONProvider;

/**
 * 
 * <br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 * 
 * @since 7.2
 */
public class TDIServletAppliation extends Application {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	@Override
	public Set<Class<?>> getClasses() {
		Set<Class<?>> classes = new HashSet<>();
		// Lifecycle / bootstrap
		classes.add(AppInitializer.class);
		// Providers
		classes.add(CustomMedia2JaxbJSONProvider.class);
		return classes;
	}

	@Override
	public Set<Object> getSingletons() {
		Set<Object> singletons = new HashSet<>();
		// Resources (singletons)
		singletons.add(new TDIAlHandler());
		return singletons;
	}
}
