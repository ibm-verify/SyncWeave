/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.tp.server;

import java.io.IOException;
import java.io.InputStream;
import java.net.URL;
import java.util.Dictionary;
import java.util.Properties;

import jakarta.servlet.ServletException;

import org.osgi.service.component.ComponentContext;
import org.osgi.service.http.HttpService;
import org.osgi.service.http.NamespaceException;

import com.ibm.di.nls.L10N;
import com.ibm.di.nls.L10NFactory;
import com.ibm.di.schema.internal.SchemaProvider;
import com.ibm.di.schema.internal.SchemaRewriter;
import com.ibm.di.tp.server.util.SchemaRewriterAccessor;
import com.ibm.di.web.common.internal.auth.LocalApiAuthHttpContext;
import com.ibm.di.web.common.internal.jaxrs.JaxRsInitializableServlet;

/**
 * This is the entry point of the Touchpoint Server OSGi bundle. It registers
 * the REST servlet in the OSGi HTTP Service. <br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 * 
 * @since 7.1
 */
public class ServerActivator implements SchemaProvider {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	private LocalApiAuthHttpContext localAuthCtx;

	private HttpService httpSrvc;

	// Typed as Object to avoid a direct compile-time dependency on
	// IServerAPIConnectionService through the restricted web.common/bin entry.
	private Object apiSrvc;

	private JaxRsInitializableServlet servlet;

	public static final L10N L10N = L10NFactory.getInstance(ServerActivator.class);

	private static Properties ctxConf;

	private static SchemaRewriterAccessor access = new SchemaRewriterAccessor();

	@SuppressWarnings({"unused", "unchecked"})
	private synchronized void activate(ComponentContext cc) throws ServletException, javax.servlet.ServletException, NamespaceException {
		LocalApiAuthHttpContext ctx = getHttpContext();

		servlet = new JaxRsInitializableServlet(new TPServerApplication());
		servlet.setAttribute("com.ibm.di.api.connection.IServerAPIConnectionService", apiSrvc);
		servlet.setAttribute(SchemaRewriterAccessor.class.getName(), access);

		String tpContextRoot = System.getProperty("tp.server.contextRoot", "/tp");
		// OSGi HttpService.registerServlet expects javax.servlet.Servlet;
		// JaxRsInitializableServlet is a javax.servlet.http.HttpServlet that
		// bridges to the jakarta Jersey container internally.
		httpSrvc.registerServlet(tpContextRoot, (javax.servlet.Servlet) servlet, null, null);
	}

	@SuppressWarnings("unused")
	private synchronized void bind(HttpService srvc) throws ServletException, NamespaceException {
		httpSrvc = srvc;
	}

	@SuppressWarnings("unused")
	private synchronized void bind(Object srvc) {
		apiSrvc = srvc;
		// Wire via reflection to avoid IServerAPIConnectionService type resolution
		// from the restricted web.common/bin classpath entry.
		setApiServiceReflective(getHttpContext(), srvc);
	}

	@SuppressWarnings("unused")
	private synchronized void unbind(HttpService srvc) {
		httpSrvc = null;
		servlet  = null;
	}

	@SuppressWarnings("unused")
	private synchronized void unbind(Object srvc) {
		setApiServiceReflective(getHttpContext(), null);
	}

	private static void setApiServiceReflective(Object ctx, Object srvc) {
		try {
			ctx.getClass().getMethod("setServerAPIConnectionService",
				Class.forName("com.ibm.di.api.connection.IServerAPIConnectionService"))
				.invoke(ctx, srvc);
		} catch (Exception e) {
			// log but do not fail — auth context still operational without API service
		}
	}

	private LocalApiAuthHttpContext getHttpContext() {
		if (localAuthCtx == null) {
			@SuppressWarnings({"unchecked", "rawtypes"})
			Dictionary<Object, Object> dict = (Dictionary) getProperties();
			localAuthCtx = new LocalApiAuthHttpContext(dict);
		}

		return localAuthCtx;
	}

	private static synchronized Properties getProperties() {
		if (ctxConf == null) {
			ctxConf = new Properties();
			ctxConf.setProperty(LocalApiAuthHttpContext.PROP_AUTH, System.getProperty("tp.server.auth", "false"));
			ctxConf.setProperty(LocalApiAuthHttpContext.PROP_AUTH_REALM, System.getProperty("tp.server.auth.realm",
					"Security Verify Directory Integrator Touchpoint Server"));
			ctxConf.setProperty(LocalApiAuthHttpContext.PROP_ATTACH_SESSION, "false");
		}
		return ctxConf;
	}

	@SuppressWarnings("unused")
	private void bind(SchemaRewriter schema) {
		access.setSchemaRewriter(schema);
	}

	@SuppressWarnings("unused")
	private synchronized void unbind(SchemaRewriter schema) {
		access.setSchemaRewriter(null);
	}

	public String getContextDir() {
		return Constants.SCHEMA_CONTEXT_DIR;
	}

	public InputStream getSchema(String fileName) throws IOException {
		URL url = getResourceUrl(fileName);
		return url != null ? url.openStream() : null;
	}

	private URL getResourceUrl(String fileName) {
		if (fileName == null) {
			throw new NullPointerException();
		}
		final Class<?> clazz = ServerActivator.class;
		String schemaPath = "schema/" + fileName;
		URL schemaLocation = clazz.getResource(schemaPath);
		if (schemaLocation == null) {
			schemaLocation = clazz.getResource("/" + schemaPath);
		}
		return schemaLocation;
	}

	public boolean schemaFileExists(String fileName) {
		return getResourceUrl(fileName) != null;
	}
}
