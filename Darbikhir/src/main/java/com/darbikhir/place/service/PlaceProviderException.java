package com.darbikhir.place.service;

/** Its message never holds the text that was searched. */
public class PlaceProviderException extends RuntimeException {

    public PlaceProviderException(String message) {
        super(message);
    }
}
