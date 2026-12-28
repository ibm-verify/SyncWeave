/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.ui.easyetl.internal;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

import com.ibm.di.ui.easyetl.internal.handler.ds.DeltaStoreHandler;
import com.ibm.di.ui.easyetl.internal.handler.etl.ConfigHandler;
import com.ibm.di.ui.easyetl.internal.handler.log.LogfilesHandler;
import com.ibm.di.ui.easyetl.internal.handler.nls.NLSHandler;
import com.ibm.di.ui.easyetl.internal.handler.server.ServerHandler;
import com.ibm.di.ui.easyetl.internal.handler.ts.TombstoneHandler;
import com.ibm.di.ui.easyetl.internal.templates.TemplatesHandler;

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
public class EasyEtlApplication extends jakarta.ws.rs.core.Application {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	@Override
	public Set<Class<?>> getClasses() {
		return new HashSet<>(Arrays.asList(AppInitializer.class));
	}

	@Override
	public Set<Object> getSingletons() {
		Set<Object> singletons = new HashSet<>();
		singletons.add(new CustomMedia2JaxbJSONProvider());
		singletons.add(new ConfigHandler());
		singletons.add(new TemplatesHandler());
		singletons.add(new DeltaStoreHandler());
		singletons.add(new TombstoneHandler());
		singletons.add(new LogfilesHandler());
		singletons.add(new ServerHandler());
		singletons.add(new NLSHandler());
		return singletons;
	}
}
