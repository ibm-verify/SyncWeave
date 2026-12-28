/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.web.common.internal.jaxrs;

import java.io.IOException;
import java.util.HashMap;
import java.util.Map;
import java.util.function.Consumer;

import javax.servlet.ServletConfig;
import javax.servlet.ServletException;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import jakarta.ws.rs.core.Application;
import jakarta.ws.rs.ext.RuntimeDelegate;

import org.apache.felix.http.jakartawrappers.HttpServletRequestWrapper;
import org.apache.felix.http.jakartawrappers.HttpServletResponseWrapper;
import org.apache.felix.http.jakartawrappers.ServletConfigWrapper;
import org.apache.felix.http.jakartawrappers.ServletContextWrapper;
import org.glassfish.jersey.internal.RuntimeDelegateImpl;
import org.glassfish.jersey.server.ResourceConfig;
import org.glassfish.jersey.servlet.ServletContainer;

/**
 * Base servlet that hosts a JAX-RS (jakarta.ws.rs) Application via the OSGi
 * HTTP service.
 * <p>
 * The Equinox HttpService in Eclipse 4.39 (Jetty ee8) only accepts
 * {@code javax.servlet} servlets, while Jersey 3.x is a {@code jakarta.servlet}
 * container. This class is therefore a {@code javax.servlet} servlet that
 * bridges every call to a Jersey {@link ServletContainer} using the Apache Felix
 * javax-to-jakarta wrappers. Sessions and context attributes are shared through
 * the wrappers, so javax {@code HttpContext} implementations and jakarta
 * resources see the same data.
 */
public class JaxRsServlet extends HttpServlet {

    private static final long serialVersionUID = 1L;

    private final Application appInstance;

    private final Map<String, Object> pendingAttributes = new HashMap<>();
    private Runnable postInitCallback;
    /**
     * Optional callback that receives the {@code jakarta.servlet.ServletContext}
     * (typed as {@code Object}) once {@link #init(ServletConfig)} completes.
     */
    private Consumer<Object> servletContextCallback;

    private ServletContainer delegate;

    // -----------------------------------------------------------------------
    // Constructors
    // -----------------------------------------------------------------------

    /** No-application constructor (Jersey is configured from init parameters). */
    public JaxRsServlet() {
        this(null);
    }

    /**
     * Construct with a JAX-RS Application instance.
     *
     * @param appInstance the Application to host
     */
    public JaxRsServlet(Application appInstance) {
        this.appInstance = appInstance;
    }

    // -----------------------------------------------------------------------
    // Pre-init attribute / callback support
    // -----------------------------------------------------------------------

    /**
     * Stage an attribute to be written into the {@code ServletContext} during
     * {@link #init(ServletConfig)}.
     */
    public void setAttribute(String name, Object value) {
        pendingAttributes.put(name, value);
    }

    /**
     * Register a callback executed once after {@link #init(ServletConfig)}
     * completes and the ServletContext is available.
     */
    public void setPostInitCallback(Runnable callback) {
        this.postInitCallback = callback;
    }

    /**
     * Register a callback that is invoked with the
     * {@code jakarta.servlet.ServletContext} (typed as {@code Object}) once
     * {@link #init(ServletConfig)} completes.
     *
     * @param callback consumer whose argument is a {@code jakarta.servlet.ServletContext}
     */
    public void setServletContextCallback(Consumer<Object> callback) {
        this.servletContextCallback = callback;
    }

    // -----------------------------------------------------------------------
    // HttpServlet lifecycle
    // -----------------------------------------------------------------------

    @Override
    public void init(ServletConfig config) throws ServletException {
        // MUST call super.init() first to set ServletConfig in parent HttpServlet
        super.init(config);

        // In OSGi, java.util.ServiceLoader runs in the calling bundle's classloader
        // context. The jakarta.ws.rs-api bundle cannot see jersey-common's
        // META-INF/services/jakarta.ws.rs.ext.RuntimeDelegate across bundle boundaries,
        // so RuntimeDelegate.getInstance() throws ClassNotFoundException during
        // Jersey's ApplicationHandler initialisation.
        // Fix: install RuntimeDelegateImpl directly before delegating to Jersey, and
        // restore the thread context classloader (TCCL) to jersey-common's classloader
        // so any further ServiceLoader calls inside Jersey resolve correctly.
        RuntimeDelegate.setInstance(new RuntimeDelegateImpl());
        ClassLoader original = Thread.currentThread().getContextClassLoader();
        Thread.currentThread().setContextClassLoader(ServletContainer.class.getClassLoader());
        try {
            ResourceConfig resourceConfig = null;
            if (appInstance != null) {
                resourceConfig = (appInstance instanceof ResourceConfig)
                        ? (ResourceConfig) appInstance
                        : ResourceConfig.forApplication(appInstance);
            }

            delegate = (resourceConfig != null) ? new ServletContainer(resourceConfig) : new ServletContainer();
            try {
                delegate.init(new ServletConfigWrapper(config));
            } catch (jakarta.servlet.ServletException e) {
                throw new ServletException(e.getMessage(), e);
            }
        } finally {
            Thread.currentThread().setContextClassLoader(original);
        }

        if (config != null && config.getServletContext() != null) {
            for (Map.Entry<String, Object> entry : pendingAttributes.entrySet()) {
                config.getServletContext().setAttribute(entry.getKey(), entry.getValue());
            }
            pendingAttributes.clear();

            if (postInitCallback != null) {
                postInitCallback.run();
                postInitCallback = null;
            }

            if (servletContextCallback != null) {
                servletContextCallback.accept(new ServletContextWrapper(config.getServletContext()));
                servletContextCallback = null;
            }
        }
    }

    @Override
    protected void service(HttpServletRequest req, HttpServletResponse resp)
            throws ServletException, IOException {
        try {
            delegate.service(new HttpServletRequestWrapper(req), new HttpServletResponseWrapper(resp));
        } catch (jakarta.servlet.ServletException e) {
            throw new ServletException(e.getMessage(), e);
        }
    }

    @Override
    public void destroy() {
        if (delegate != null) {
            delegate.destroy();
            delegate = null;
        }
    }
}
