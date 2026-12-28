/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.api.rest.internal;

import java.io.IOException;
import java.io.UnsupportedEncodingException;
import java.net.InetAddress;
import java.net.NetworkInterface;
import java.net.URL;
import java.util.Base64;
import java.util.Dictionary;
import java.util.Hashtable;

import javax.naming.Context;
import javax.naming.NamingEnumeration;
import javax.naming.NamingException;
import javax.naming.directory.Attribute;
import javax.naming.directory.SearchControls;
import javax.naming.directory.SearchResult;
import javax.naming.ldap.InitialLdapContext;
import javax.servlet.http.Cookie;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

import org.osgi.service.http.HttpContext;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Self-contained HttpContext for com.ibm.di.api.rest.
 * Implements HttpContext directly — no dependency on LocalApiAuthHttpContext or
 * LdapAuthHttpContext — so this class compiles cleanly regardless of whether
 * the shared com.ibm.di.web.common jar is present on the flat javac classpath.
 */
public class RestAuthHttpContext implements HttpContext {

	public static final String PROP_AUTH       = "dashboard.auth";
	public static final String PROP_LOCALHOST  = "dashboard.auth.localhost";
	public static final String PROP_REMOTE     = "dashboard.auth.remote";
	public static final String PROP_LDAP_URL   = "dashboard.auth.ldap.url";
	public static final String PROP_LDAP_GROUP = "dashboard.auth.ldap.group";

	public static final String AUTH_NONE       = "none";
	public static final String AUTH_DENIED     = "deny";
	public static final String AUTH_PROPERTIES = "properties";
	public static final String AUTH_LDAP       = "ldap";

	private static final String MAX_AGE_PROP      = "sdi.maxAge";
	private static final String HDR_AUTHORIZATION = "Authorization";
	private static final int    SESSION_MAX_AGE   = 3 * 60; // seconds

	private static final Logger log = LoggerFactory.getLogger(RestAuthHttpContext.class);

	private final HttpContext delegate;
	private final boolean     authEnabled;
	private final String      localhost;
	private final String      remote;
	private final String      ldapUrl;
	private final String      ldapGroupUrl;
	private final Dictionary<Object, Object> props;

	/** Wired by ServerActivator; typed Object to avoid importing IServerAPIConnectionService. */
	private volatile Object apiService;

	public RestAuthHttpContext(HttpContext defaultHttpContext,
			Dictionary<Object, Object> props) {
		this.delegate = defaultHttpContext;
		this.props    = props;

		Object v = props.get(PROP_AUTH);
		this.authEnabled = Boolean.parseBoolean(v != null ? v.toString() : null);

		v = props.get(PROP_LOCALHOST);
		this.localhost = v != null ? v.toString() : null;

		v = props.get(PROP_REMOTE);
		this.remote = v != null ? v.toString() : null;

		v = props.get(PROP_LDAP_URL);
		this.ldapUrl = v != null ? v.toString() : null;

		v = props.get(PROP_LDAP_GROUP);
		this.ldapGroupUrl = v != null ? v.toString() : null;
	}

	/** Accept the server API service. Object-typed to avoid cross-bundle import. */
	public synchronized void setApiService(Object srvc) {
		this.apiService = srvc;
	}

	// -----------------------------------------------------------------------
	// HttpContext
	// -----------------------------------------------------------------------

	@Override
	public String getMimeType(String name) {
		return delegate != null ? delegate.getMimeType(name) : null;
	}

	@Override
	public URL getResource(String name) {
		return delegate != null ? delegate.getResource(name) : null;
	}

	@Override
	public boolean handleSecurity(HttpServletRequest request,
			HttpServletResponse response) throws IOException {

		if (!authEnabled) {
			return true;
		}

		HttpSession session = request.getSession(false);

		if (session != null && !session.isNew() && !sessionHasExpired(session)) {
			return true;
		}

		String username = null;
		boolean result;
		try {
			final String[] credentials = parseCredentials(request);
			username = credentials[0];
			final String password = credentials[1];
			result = authenticate(request, username, password);
		} catch (Exception e) {
			result = false;
		}

		if (result) {
			request.setAttribute(HttpContext.REMOTE_USER, username);
			request.setAttribute(HttpContext.AUTHENTICATION_TYPE, "BASIC");
		} else {
			invalidateSession(response, session);
			response.sendError(HttpServletResponse.SC_UNAUTHORIZED);
		}

		return result;
	}

	// -----------------------------------------------------------------------
	// Auth logic
	// -----------------------------------------------------------------------

	private boolean authenticate(HttpServletRequest request,
			String username, String password) {
		try {
			if (isLocalHostRequest(request)) {
				if (localhost == null || AUTH_NONE.equals(localhost))
					return true;
				return checkCredentials(username, password, localhost);
			} else {
				if (remote == null || AUTH_NONE.equals(remote))
					return true;
				return checkCredentials(username, password, remote);
			}
		} catch (Exception e) {
			return false;
		}
	}

	private boolean checkCredentials(String username, String password,
			String method) throws Exception {

		if (AUTH_DENIED.equals(method)) {
			return false;

		} else if (username != null && AUTH_PROPERTIES.equals(method)) {
			String propname = "dashboard.auth.user." + username;
			if (props != null) {
				Object pwd = props.get(propname);
				if (pwd != null && pwd.equals(password)) {
					return true;
				}
			}
			return false;

		} else if (username != null && AUTH_LDAP.equals(method)) {
			try {
				String dn = username;
				InitialLdapContext ldap = null;

				if (username.matches(".*@.*")) {
					ldap = getLdapContext(null, null);
					SearchControls cons = new SearchControls();
					cons.setCountLimit(2);
					cons.setSearchScope(SearchControls.SUBTREE_SCOPE);
					cons.setTimeLimit(10 * 1000);
					NamingEnumeration<SearchResult> result =
							ldap.search("", "(mail=" + username + ")", cons);
					if (result != null && result.hasMore()) {
						dn = result.nextElement().getNameInNamespace();
					}
					if (result != null && result.hasMore()) {
						dn = null;
					}
					ldap.close();
				}

				if (dn != null) {
					ldap = getLdapContext(dn, password);
					ldap.close();
					checkMembership(dn);
					return true;
				}
			} catch (Exception e) {
				log.error(username, e);
				return false;
			}
		}
		return false;
	}

	// -----------------------------------------------------------------------
	// Session helpers
	// -----------------------------------------------------------------------

	private boolean sessionHasExpired(HttpSession session) {
		Object maxAgeObj = session.getAttribute(MAX_AGE_PROP);
		if (maxAgeObj == null) {
			session.setAttribute(MAX_AGE_PROP,
					Long.valueOf(java.time.Instant.now().getEpochSecond() + SESSION_MAX_AGE));
			return false;
		}
		return ((Long) maxAgeObj) < java.time.Instant.now().getEpochSecond();
	}

	private void invalidateSession(HttpServletResponse response, HttpSession session) {
		if (session != null) {
			Cookie cookie = new Cookie("SDISessionID", "");
			cookie.setMaxAge(0);
			cookie.setPath("/");
			cookie.setHttpOnly(true);
			response.addCookie(cookie);
			session.setAttribute(MAX_AGE_PROP, Long.valueOf(0L));
		}
	}

	private String[] parseCredentials(HttpServletRequest request)
			throws IllegalArgumentException, UnsupportedEncodingException {
		String authHeader = request.getHeader(HDR_AUTHORIZATION);
		if (authHeader == null || authHeader.isEmpty()) {
			throw new IllegalArgumentException("Missing Authorization header");
		}
		authHeader = authHeader.trim();
		int sp = authHeader.indexOf(' ');
		if (sp < 0 || !"Basic".equalsIgnoreCase(authHeader.substring(0, sp))) {
			throw new IllegalArgumentException("Unsupported or missing auth scheme");
		}
		byte[] decoded = Base64.getDecoder().decode(authHeader.substring(sp).trim());
		String authData = new String(decoded, "UTF-8");
		int colon = authData.indexOf(':');
		if (colon < 0) {
			throw new IllegalArgumentException("Invalid Authorization header syntax");
		}
		return new String[] { authData.substring(0, colon), authData.substring(colon + 1) };
	}

	// -----------------------------------------------------------------------
	// LDAP helpers
	// -----------------------------------------------------------------------

	private boolean isLocalHostRequest(HttpServletRequest request) {
		try {
			InetAddress addr = InetAddress.getByName(request.getRemoteAddr());
			if (addr.isAnyLocalAddress() || addr.isLoopbackAddress())
				return true;
			try {
				return NetworkInterface.getByInetAddress(addr) != null;
			} catch (Exception e) {
				return false;
			}
		} catch (Exception e) {
			return false;
		}
	}

	private void checkMembership(String dn) throws Exception {
		if (ldapGroupUrl == null || ldapGroupUrl.isEmpty())
			return;
		InitialLdapContext ldap = getGroupLdapContext();
		try {
			SearchControls cons = new SearchControls();
			cons.setSearchScope(SearchControls.OBJECT_SCOPE);
			cons.setTimeLimit(10 * 1000);
			NamingEnumeration<SearchResult> result =
					ldap.search(ldapGroupUrl, "objectClass=*", cons);
			if (result != null && result.hasMore()) {
				SearchResult next = result.nextElement();
				Attribute attr = next.getAttributes().get("uniquemember");
				if (attr == null)
					attr = next.getAttributes().get("member");
				if (attr == null)
					throw new Exception("Group has no 'member' or 'uniquemember' attribute");
				for (int i = 0; i < attr.size(); i++) {
					if (attr.get(i).toString().equalsIgnoreCase(dn))
						return;
				}
				throw new Exception(dn + " is not a member of " + ldapGroupUrl);
			}
		} finally {
			ldap.close();
		}
		throw new Exception(ldapGroupUrl + " does not exist");
	}

	private InitialLdapContext getGroupLdapContext() throws NamingException {
		Hashtable<String, String> ht = new Hashtable<>();
		if (ldapGroupUrl.startsWith("ldap:"))
			ht.put(InitialLdapContext.PROVIDER_URL, ldapGroupUrl);
		else
			ht.put(InitialLdapContext.PROVIDER_URL,
					ldapUrl.substring(0, ldapUrl.lastIndexOf("/")));
		ht.put(Context.INITIAL_CONTEXT_FACTORY, "com.sun.jndi.ldap.LdapCtxFactory");
		return new InitialLdapContext(ht, null);
	}

	private InitialLdapContext getLdapContext(String user, String pass)
			throws NamingException {
		Hashtable<String, String> ht = new Hashtable<>();
		ht.put(InitialLdapContext.PROVIDER_URL, ldapUrl);
		ht.put(Context.INITIAL_CONTEXT_FACTORY, "com.sun.jndi.ldap.LdapCtxFactory");
		if (user != null) {
			ht.put(Context.SECURITY_AUTHENTICATION, "simple");
			ht.put(Context.SECURITY_PRINCIPAL, user);
			if (pass != null)
				ht.put(Context.SECURITY_CREDENTIALS, pass);
		}
		return new InitialLdapContext(ht, null);
	}
}
