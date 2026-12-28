/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.web.common.internal.wink;

import java.util.Collections;
import java.util.Set;

import jakarta.ws.rs.core.Application;

/**
 * Responsible for enabling Atom Service Document auto-generation as the root
 * resource. Exposes itself as a JAX-RS {@link Application}; the concrete
 * Jersey wiring is provided by {@code com.ibm.di.jaxrs.impl}.<br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 *
 * @since 7.2
 */
public class AtomServiceDocEnabler extends Application {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	/**
	 * Returns an empty set; resource and provider classes are registered
	 * programmatically by the caller via the JAX-RS runtime.
	 */
	@Override
	public Set<Class<?>> getClasses() {
		return Collections.emptySet();
	}
}
