/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.ui.webui.internal;

import java.util.HashSet;
import java.util.Set;

import jakarta.ws.rs.core.Application;

import com.ibm.di.ui.webui.internal.handler.ds.DeltaStoreHandler;
import com.ibm.di.ui.webui.internal.handler.etl.ConfigHandler;
import com.ibm.di.ui.webui.internal.handler.files.FileHandler;
import com.ibm.di.ui.webui.internal.handler.ldapsync.LDAPSync;
import com.ibm.di.ui.webui.internal.handler.log.LogfilesHandler;
import com.ibm.di.ui.webui.internal.handler.nls.NLSHandler;
import com.ibm.di.ui.webui.internal.handler.server.ScriptHandler;
import com.ibm.di.ui.webui.internal.handler.server.ServerHandler;
import com.ibm.di.ui.webui.internal.handler.ts.TombstoneHandler;
import com.ibm.di.ui.webui.internal.templates.TemplatesHandler;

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
public class WebUiAppliation extends Application {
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
		singletons.add(new ConfigHandler());
		singletons.add(new TemplatesHandler());
		singletons.add(new DeltaStoreHandler());
		singletons.add(new TombstoneHandler());
		singletons.add(new LogfilesHandler());
		singletons.add(new ServerHandler());
		singletons.add(new NLSHandler());
		singletons.add(new FileHandler());
		singletons.add(new LDAPSync());
		singletons.add(new ScriptHandler());
		return singletons;
	}
}
