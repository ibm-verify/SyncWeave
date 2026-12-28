package com.ibm.di.test.http;

import java.io.IOException;
import java.net.URI;

import jakarta.servlet.ServletContext;
import jakarta.servlet.ServletException;
import jakarta.ws.rs.core.Application;

import org.apache.felix.http.javaxwrappers.HttpServletRequestWrapper;
import org.apache.felix.http.javaxwrappers.HttpServletResponseWrapper;
import org.apache.felix.http.javaxwrappers.ServletConfigWrapper;
import org.junit.Before;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.mock.web.MockServletConfig;

import javax.servlet.http.HttpServlet;

import com.ibm.di.web.common.internal.jaxrs.JaxRsInitializableServlet;

/**
 * 
 * <br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 * 
 * @since 7.1
 */
public class WinkHttpClientContext extends HttpClientContext {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.server.CopyRight.OBJECT_CODE;

	/** this is the uri that the wink code will generate */
	public static final String CONTEXT_ROOT_USED_BY_WINK = "http://localhost:80";

	protected HttpServlet servlet;
	protected MockServletConfig servletConfig = new MockServletConfig();

	private Class<? extends Application> app;

	private Class<? extends Application> dep;

	public WinkHttpClientContext() {
	}

	public WinkHttpClientContext(Class<? extends Application> app, Class<? extends Application> dep) {
		this.app = app;
		this.dep = dep;
	}

	public HttpServlet getServlet() {
		try {
			return new JaxRsInitializableServlet(getApplicationClass().getDeclaredConstructor().newInstance());
		} catch (ReflectiveOperationException e) {
			throw new IllegalStateException("Cannot instantiate " + getApplicationClass(), e);
		}
	}

	@Before
	public void setUp() throws Exception {
		servlet = getServlet();
		if (isAutoInit()) {
			initContext();
		}
	}

	protected void preInitHook() {
	}

	protected void postInitHook() {
	}

	/**
	 * Passes the test to the servlet instance simulating AS behaviour.
	 * 
	 * @param request
	 *            the filled request
	 * @return a new response as filled by the servlet
	 * @throws IOException
	 * @throws ServletException
	 */
	public MockHttpServletResponse invoke(MockHttpServletRequest request) throws ServletException, IOException {
		MockHttpServletResponse response = new MockHttpServletResponse();

		preInvokeHook();
		// Spring 7 mocks are jakarta.servlet; the OSGi-facing servlet is javax.servlet.
		try {
			servlet.service(new HttpServletRequestWrapper(request), new HttpServletResponseWrapper(response));
		} catch (javax.servlet.ServletException e) {
			throw new ServletException(e.getMessage(), e.getCause() != null ? e.getCause() : e);
		}
		postInvokeHook();

		return response;
	}

	protected void preInvokeHook() {
	}

	protected void postInvokeHook() {
	}

	/*
	 * (non-Javadoc)
	 * 
	 * @see com.ibm.di.tp.WinkTestBase#getApplicationClassName()
	 */
	protected Class<? extends Application> getApplicationClass() {
		return app;
	}

	/*
	 * (non-Javadoc)
	 * 
	 * @see com.ibm.di.tp.WinkTestBase#getApplicationClassName()
	 */
	protected Class<? extends Application> getDeploymentConfigurationClass() {
		return dep;
	}

	protected boolean isAutoInit() {
		return true;
	}

	protected void initContext() throws ServletException {
		preInitHook();
		// if (getApplicationClass() != null) {
		// servletConfig.addInitParameter("jakarta.ws.rs.Application",
		// getApplicationClass().getCanonicalName());
		// }
		try {
			servlet.init(new ServletConfigWrapper(servletConfig));
		} catch (javax.servlet.ServletException e) {
			throw new ServletException(e.getMessage(), e.getCause() != null ? e.getCause() : e);
		}
		postInitHook();
	}

	private static String getUriPath(String requestURI) {
		URI reqUri = URI.create(requestURI);
		if (reqUri.isAbsolute()) {
			requestURI = reqUri.getRawPath();
		}
		return requestURI;
	}

	@Override
	public MockHttpServletRequest constructMockRequest(String method, String requestURI, String acceptHeader) {
		// make sure the URL is relative so the wink code can work.
		return super.constructMockRequest(method, getUriPath(requestURI), acceptHeader, servletConfig.getServletContext());
	}

	@Override
	public MockHttpServletRequest constructMockRequest(String method, String requestURI, String acceptHeader, ServletContext ctx) {
		// make sure the URL is relative so the wink code can work.
		return super.constructMockRequest(method, getUriPath(requestURI), acceptHeader, ctx);
	}

	@Override
	public MockHttpServletRequest constructMockRequest(String method, String requestURI, String acceptHeader, String contentType,
			byte[] content) {
		return super.constructMockRequest(method, getUriPath(requestURI), acceptHeader, contentType, content, servletConfig
				.getServletContext());
	}

	@Override
	public MockHttpServletRequest constructMockRequest(String method, String requestURI, String acceptHeader, String contentType,
			byte[] content, ServletContext ctx) {
		return super.constructMockRequest(method, getUriPath(requestURI), acceptHeader, contentType, content, ctx);
	}

	/*
	 * (non-Javadoc)
	 * 
	 * @see com.ibm.di.test.http.HttpClientContext#getHttpRootURI()
	 */
	@Override
	public String getHttpRootURI() {
		return "/";
	}
}
