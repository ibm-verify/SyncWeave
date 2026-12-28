/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.tdi.rest;

import java.util.HashSet;
import java.util.Set;

import jakarta.ws.rs.core.Application;

/**
 * JAX-RS Application for the SDI Common REST API.
 * Uses jakarta.ws.rs.core.Application directly to avoid any dependency on
 * Jersey-specific ResourceConfig, which references javax.ws.rs types that
 * are not on the build classpath for this bundle.
 *
 * @since 7.2
 */
public class CommonRestApplication extends Application {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	@Override
	public Set<Class<?>> getClasses() {
		Set<Class<?>> classes = new HashSet<>();
		classes.add(AppInitializer.class);
		return classes;
	}

	@Override
	public Set<Object> getSingletons() {
		Set<Object> singletons = new HashSet<>();
		singletons.add(new ALHandler());
		if (Boolean.getBoolean("com.ibm.tdi.rest.master.server")) {
			singletons.add(new MasterServer());
		}
		return singletons;
	}
}
