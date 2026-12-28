/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.api.rest.internal;

import java.util.Dictionary;
import java.util.Hashtable;
import java.util.Properties;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.function.Consumer;

import javax.servlet.Servlet;
import javax.servlet.ServletException;
import jakarta.servlet.ServletContext;

import org.osgi.framework.ServiceRegistration;
import org.osgi.service.component.ComponentContext;
import org.osgi.service.http.HttpContext;
import org.osgi.service.http.HttpService;
import org.osgi.service.http.NamespaceException;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

import com.ibm.di.api.DIException;
import com.ibm.di.api.connection.IServerAPIConnectionService;
import com.ibm.di.api.rest.internal.listener.ListenerFactory;
import com.ibm.di.api.rest.internal.registry.ListenerRegistry;
import com.ibm.di.api.rest.internal.registry.UserDataRegistry;
import com.ibm.di.api.rest.internal.util.EnvUtils;
import com.ibm.di.http.jetty.listener.internal.HttpSessionListenerProvider;
import com.ibm.di.web.common.internal.auth.LocalApiAuthHttpContext;
import com.ibm.di.web.common.internal.jaxrs.JaxRsServlet;

/**
 * This is the entry point of the ReST Server API OSGi bundle. It registers the
 * REST servlet in the OSGi HTTP Service and wires expected components through
 * the {@link ServletContext}. <br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 *
 * @since 7.2
 */
public class ServerActivator {

	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	private static final Logger log = LoggerFactory.getLogger(ServerActivator.class);

	private RestAuthHttpContext localAuthCtx;

	private HttpService httpSrvc;

	private IServerAPIConnectionService apiSrvc;

	private JaxRsServlet servlet;

	private static Properties ctxConf;

	private ServiceRegistration sessionCleanerReg;

	private static boolean useLdapAuth = true;

	@SuppressWarnings("unused")
	private synchronized void activate(ComponentContext cc) throws ServletException, NamespaceException, DIException {
		HttpContext ctx = getHttpContext();

		servlet = new JaxRsServlet(new RestApplication());

		// Set attributes before registration - servlet will apply them after init
		servlet.setAttribute(IServerAPIConnectionService.class.getCanonicalName(), apiSrvc);
		servlet.setAttribute(UserDataRegistry.class.getName(), new UserDataRegistry());
		servlet.setAttribute(ListenerRegistry.class.getName(), new ListenerRegistry());

		// Set callback to complete registrations after servlet initialization.
		// The servlet context is passed as Object (a jakarta.servlet.ServletContext
		// wrapping the javax HttpService context).
		final ComponentContext finalCc = cc;
		servlet.setServletContextCallback(new Consumer<Object>() {
			public void accept(Object ctx) {
				ServletContext servletContext = (ServletContext) ctx;
				sessionCleanerReg = finalCc.getBundleContext().registerService(
					HttpSessionListenerProvider.class.getCanonicalName(),
					new SessionCleaner(servletContext), null);
				servletContext.setAttribute(ExecutorService.class.getName(), Executors.newCachedThreadPool());
				// ListenerFactory requires a live IServerAPIConnection; build it now
				// but tolerate a transient failure — EnvUtils.getListenerFactory() will
				// retry lazily on the first real request.
				try {
					servletContext.setAttribute(ListenerFactory.class.getName(),
						new ListenerFactory(EnvUtils.getServerApiConnection(servletContext), servletContext));
				} catch (DIException e) {
					log.warn("ListenerFactory could not be created during init; will retry on first request");
				}
			}
		});

		String restContextRoot = System.getProperty("api.rest.contextRoot", "/rest");
		httpSrvc.registerServlet(restContextRoot, (Servlet) servlet, null, ctx);

		log.info(AppConstants.L10N.getString("REST.API.SERVER.ACTIVE"));
	}

	@SuppressWarnings("unused")
	private synchronized void bind(HttpService srvc) throws ServletException, NamespaceException {
		httpSrvc = srvc;
	}

	@SuppressWarnings("unused")
	private synchronized void bind(IServerAPIConnectionService srvc) {
		apiSrvc = srvc;
		if (localAuthCtx != null) {
			localAuthCtx.setApiService(srvc);
		}
	}

	@SuppressWarnings("unused")
	private synchronized void unbind(HttpService srvc) {
		httpSrvc = null;
		servlet = null;
	}

	@SuppressWarnings("unused")
	private synchronized void unbind(IServerAPIConnectionService srvc) {
		if (localAuthCtx != null) {
			localAuthCtx.setApiService(null);
		}
	}

	@SuppressWarnings("unused")
	private synchronized void bindServiceLocatorGenerator(Object generator) {
		// This method exists solely to create a dependency on ServiceLocatorGenerator.
		// The activator won't start until SPI Fly has registered this service,
		// ensuring HK2 is ready before Jersey initialises.
	}

	@SuppressWarnings("unused")
	private synchronized void unbindServiceLocatorGenerator(Object generator) {
		// No-op
	}

	@SuppressWarnings("unused")
	private synchronized void deactivate(ComponentContext cc) throws ServletException, NamespaceException {
		sessionCleanerReg.unregister();
		sessionCleanerReg = null;
		log.info(AppConstants.L10N.getString("REST.API.SERVER.INACTIVE"));
	}

	private HttpContext getHttpContext() {
		if (localAuthCtx == null) {
			Dictionary<Object, Object> props = new Hashtable<>();
			Properties p = getProperties();
			for (String key : p.stringPropertyNames()) {
				props.put(key, p.getProperty(key));
			}
			localAuthCtx = new RestAuthHttpContext(
				httpSrvc.createDefaultHttpContext(), props);
		}
		return localAuthCtx;
	}

	private static synchronized Properties getProperties() {
		if (ctxConf == null) {
			ctxConf = new Properties();
			ctxConf.setProperty(LocalApiAuthHttpContext.PROP_AUTH, System.getProperty("api.rest.auth", "false"));
			ctxConf.setProperty(LocalApiAuthHttpContext.PROP_AUTH_REALM, System.getProperty("api.rest.auth.realm",
					"Security Verify Directory Integrator REST Server API"));
			ctxConf.setProperty(LocalApiAuthHttpContext.PROP_ATTACH_SESSION, "true");
		}
		return ctxConf;
	}
}
