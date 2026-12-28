/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.api.rest.internal.listener;

import java.rmi.RemoteException;

import com.ibm.di.web.common.atom.AtomText;
import jakarta.servlet.ServletContext;

import com.ibm.di.api.ConfigEvent;
import com.ibm.di.api.DIException;
import com.ibm.di.api.bind.PollChannel;
import com.ibm.di.api.remote.ConfigurationFileListener;
import com.ibm.di.api.rest.internal.util.EventMapper;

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
public class ConfigFileEventQueueProducer extends QueueProducerBase implements ConfigurationFileListener {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.server.CopyRight.OBJECT_CODE;

	/**
	 * @param channel
	 * @param sctx
	 * @throws DIException
	 */
	public ConfigFileEventQueueProducer(PollChannel channel, ServletContext sctx) throws DIException {
		super(channel, sctx);
	}

	public void handleEvent(ConfigEvent evt) throws RemoteException {
		try {
			publishMessage(EventMapper.mapConfigEvent(evt));
		} catch (DIException e) {
			e.printStackTrace();
		}
	}
}
