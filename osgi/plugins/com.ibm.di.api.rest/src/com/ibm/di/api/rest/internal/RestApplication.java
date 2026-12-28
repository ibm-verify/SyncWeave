/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.api.rest.internal;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

import com.ibm.di.api.rest.internal.handler.InternalAccessor;
import com.ibm.di.api.rest.internal.handler.ServiceDocument;
import com.ibm.di.api.rest.internal.handler.ci.ConfigInstanceFeed;
import com.ibm.di.api.rest.internal.handler.config.ConfigurationDir;
import com.ibm.di.api.rest.internal.handler.listener.ListenerFeedDelegate;
import com.ibm.di.api.rest.internal.handler.server.ServerFeed;
import com.ibm.di.api.rest.internal.handler.tombstone.TsCiFeed;
import com.ibm.di.api.rest.internal.provider.CustomMediaTypeToJaxbJSONProviderDelegator;
import com.ibm.di.api.rest.internal.provider.RestBindingContextResolver;

/**
 * The JAX-RS Application entry point. <br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 *
 * @since 7.2
 */
public class RestApplication extends jakarta.ws.rs.core.Application {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	@Override
	public Set<Class<?>> getClasses() {
		return new HashSet<>(Arrays.asList(
			CustomMediaTypeToJaxbJSONProviderDelegator.class,
			RestBindingContextResolver.class
		));
	}

	@Override
	public Set<Object> getSingletons() {
		Set<Object> s = new HashSet<>();
		s.add(new ServiceDocument());
		s.add(new ServerFeed());
		s.add(new ConfigurationDir());
		s.add(new ConfigInstanceFeed());
		s.add(new ListenerFeedDelegate());
		s.add(new TsCiFeed());
		s.add(new InternalAccessor());
		return s;
	}
}
